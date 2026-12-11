"""ControlWiiv receiver: phone TCP -> Cemu DSU on localhost, stdlib only."""
from __future__ import annotations

import argparse
import asyncio
import contextlib
import hmac
import json
import logging
import secrets
import socket
import struct
import threading
import time
from dataclasses import dataclass

try:
    from receiver.dsu import DATA, INFO, MAC, VERSION, DsuCodec, Pad
except ImportError:
    from dsu import DATA, INFO, MAC, VERSION, DsuCodec, Pad

LOG = logging.getLogger("ControlWiiv")


@dataclass
class Subscription:
    expires: float


class DsuProtocol(asyncio.DatagramProtocol):
    def __init__(self, receiver: Receiver):
        self.receiver = receiver
        self.transport = None

    def connection_made(self, transport):
        self.transport = transport

    def datagram_received(self, raw, addr):
        receiver = self.receiver
        try:
            kind, body = receiver.codec.decode(raw)
            if kind == VERSION:
                self.transport.sendto(receiver.codec.packet(VERSION, struct.pack("<H", 1001)), addr)
            elif kind == INFO and len(body) >= 4:
                count, = struct.unpack_from("<i", body)
                if not 0 <= count <= 4 or len(body) < count + 4:
                    return
                for slot in body[4:4 + count]:
                    if slot < 4:
                        self.transport.sendto(receiver.codec.packet(INFO, receiver.codec.info(slot) + b"\0"), addr)
            elif kind == DATA and len(body) >= 8:
                flags, slot = body[:2]
                if flags & ~3:
                    return
                # Either requested selector may match (the DSU protocol uses OR).
                match = flags == 0 or (flags & 1 and slot == 0) or (flags & 2 and body[2:8] == MAC)
                if match and (addr in receiver.subscribers or len(receiver.subscribers) < 16):
                    receiver.subscribers[addr] = Subscription(time.monotonic() + 5)
        except (ValueError, struct.error):
            pass

    def error_received(self, exc):
        LOG.debug("DSU: %s", exc)


class Receiver:
    def __init__(self, pin: str, host: str = "0.0.0.0", phone_port: int = 26761, dsu_port: int = 26760):
        self.pin, self.host, self.phone_port, self.dsu_port = pin, host, phone_port, dsu_port
        self.codec = DsuCodec()
        self.pad = Pad()
        self.last_input = 0.0
        self.peer: asyncio.StreamWriter | None = None
        self.subscribers: dict[tuple, Subscription] = {}
        self.server = None
        self.dsu = None
        self.ticker = None
        self.phone_name = "Esperando al celular"
        self.error = ""
        self.frames = 0
        self.motion_time = 0
        self._last_sensor = None
        self._sensor_offset = 0
        self._waiting = 0
        self.sequence = 0
        self.closed = False

    @property
    def cemu_active(self):
        return any(sub.expires > time.monotonic() for sub in self.subscribers.values())

    @property
    def input_active(self):
        return self.peer is not None and time.monotonic() - self.last_input < .35

    async def start(self):
        loop = asyncio.get_running_loop()
        transport, self.dsu = await loop.create_datagram_endpoint(lambda: DsuProtocol(self),
            local_addr=("127.0.0.1", self.dsu_port))
        self.dsu_port = transport.get_extra_info("sockname")[1]
        try:
            self.server = await asyncio.start_server(self.handle_phone, self.host, self.phone_port, limit=4096)
        except BaseException:
            transport.close()
            raise
        self.phone_port = self.server.sockets[0].getsockname()[1]
        self.ticker = asyncio.create_task(self.publish())
        LOG.info("Receptor TCP %s:%s | Cemu DSU 127.0.0.1:%s | PIN %s",
                 self.host, self.phone_port, self.dsu_port, self.pin)

    async def close(self):
        if self.closed:
            return
        self.closed = True
        # Cemu can retain its last state after a DSU server disappears.
        # Release everything before closing the UDP socket, including on GUI exit.
        if self.dsu and self.dsu.transport:
            self.sequence += 1
            neutral = self.codec.pad_packet(Pad(), self.sequence,
                max(self.motion_time + 1, time.monotonic_ns() // 1000))
            for addr in list(self.subscribers):
                self.dsu.transport.sendto(neutral, addr)
        if self.peer:
            self.peer.close()
        if self.server:
            self.server.close()
            await self.server.wait_closed()
        if self.ticker:
            self.ticker.cancel()
            with contextlib.suppress(asyncio.CancelledError):
                await self.ticker
        if self.dsu and self.dsu.transport:
            self.dsu.transport.close()

    async def send(self, writer, data):
        writer.write(json.dumps(data, separators=(",", ":"), allow_nan=False).encode() + b"\n")
        await asyncio.wait_for(writer.drain(), 2)

    async def read(self, reader, timeout):
        raw = await asyncio.wait_for(reader.readline(), timeout)
        if not raw:
            raise ConnectionError("Disconnected")
        data = json.loads(raw)
        if not isinstance(data, dict):
            raise ValueError("Expected object")
        return data

    async def handle_phone(self, reader, writer):
        # Cap unauthenticated handshakes too; one player owns the pad at a time.
        self._waiting += 1
        try:
            if self._waiting > 8:
                return
            writer.get_extra_info("socket").setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            hello = await self.read(reader, 5)
            if hello.get("type") != "hello" or hello.get("v") != 1:
                await self.send(writer, {"type": "error", "message": "Versión de app incompatible"})
                return
            if not hmac.compare_digest(str(hello.get("pin", "")).encode(), self.pin.encode()):
                await self.send(writer, {"type": "error", "message": "PIN incorrecto. Revisa el receptor de Windows."})
                await asyncio.sleep(.5)
                return
            if self.peer is not None:
                await self.send(writer, {"type": "error", "message": "Ya hay otro celular conectado"})
                return
            self.peer = writer
            self.phone_name = str(hello.get("name", "Android"))[:64]
            self.pad = Pad()
            self.last_input = 0
            self._last_sensor = None
            sequence = -1
            await self.send(writer, {"type": "welcome", "v": 1})
            LOG.info("Celular conectado: %s", writer.get_extra_info("peername"))
            while True:
                data = await self.read(reader, 4)
                if data.get("type") == "ping":
                    sent = data.get("sent")
                    if type(sent) is not int:
                        raise ValueError("Invalid ping")
                    await self.send(writer, {"type": "pong", "sent": sent, "cemu": self.cemu_active})
                elif data.get("type") == "state":
                    seq = data.get("seq")
                    if type(seq) is not int or seq <= sequence or not 0 <= seq < 2**53:
                        raise ValueError("Invalid sequence")
                    pad = Pad.from_json(data)
                    sequence = seq
                    # Translate the phone monotonic clock into a continuous receiver clock.
                    if self._last_sensor is None or pad.motion_us < self._last_sensor:
                        self._sensor_offset = time.monotonic_ns() // 1000 - pad.motion_us
                    if pad.motion_us != self._last_sensor:
                        self.motion_time = max(self.motion_time + 1, pad.motion_us + self._sensor_offset)
                        self._last_sensor = pad.motion_us
                    self.pad = pad
                    self.last_input = time.monotonic()
                    self.frames += 1
                    await self.send(writer, {"type": "ack", "seq": seq})
                else:
                    raise ValueError("Unknown message")
        except (ConnectionError, TimeoutError, ValueError, UnicodeError, OSError, RecursionError) as exc:
            LOG.debug("Phone connection closed: %s", exc)
        finally:
            self._waiting -= 1
            if self.peer is writer:
                self.peer = None
                self.pad = Pad()
                self.phone_name = "Esperando al celular"
                LOG.info("Celular desconectado; controles liberados")
            writer.close()
            with contextlib.suppress(ConnectionError, OSError):
                await writer.wait_closed()

    async def publish(self):
        loop = asyncio.get_running_loop()
        deadline = loop.time()
        while True:
            now = time.monotonic()
            self.subscribers = {addr: sub for addr, sub in self.subscribers.items() if sub.expires > now}
            pad = self.pad if self.input_active else Pad()
            timestamp = self.motion_time if self.input_active else max(self.motion_time, time.monotonic_ns() // 1000)
            self.sequence += 1
            packet = self.codec.pad_packet(pad, self.sequence, timestamp)
            for addr in list(self.subscribers):
                self.dsu.transport.sendto(packet, addr)
            deadline += 1 / 60
            if deadline < loop.time():
                deadline = loop.time()
            await asyncio.sleep(max(0, deadline - loop.time()))


def local_addresses():
    addresses = set()
    try:
        for item in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            address = item[4][0]
            if not address.startswith("127."):
                addresses.add(address)
    except OSError:
        pass
    return sorted(addresses)


def run_gui(receiver):
    import tkinter as tk
    from tkinter import messagebox
    loop = asyncio.new_event_loop()
    ready = threading.Event()

    def worker():
        asyncio.set_event_loop(loop)
        try:
            loop.run_until_complete(receiver.start())
        except OSError as exc:
            receiver.error = str(exc)
            ready.set()
            loop.close()
            return
        ready.set()
        loop.run_forever()
        loop.close()

    threading.Thread(target=worker, daemon=True).start()
    ready.wait(5)
    root = tk.Tk()
    root.title("ControlWiiv · Receptor para Cemu")
    root.geometry("610x580")
    root.minsize(570, 540)
    root.configure(bg="#0a1017")
    if receiver.error:
        messagebox.showerror("No se pudo iniciar", f"El puerto está ocupado o no disponible.\nCierra otro receptor o servidor DSU.\n\n{receiver.error}")
        root.destroy()
        return

    def label(text, size=12, color="#a2b4c3", **kwargs):
        item = tk.Label(root, text=text, font=("Segoe UI", size), fg=color, bg="#0a1017", **kwargs)
        item.pack(pady=6, padx=24)
        return item

    label("CONTROLWIIV", 24, "#71e1d1")
    label("RECEPTOR PARA CEMU  /  JUGADOR 1", 10)
    label("PIN de conexión", 11)
    label(receiver.pin, 38, "#71e1d1")
    label("IP de esta computadora", 11)
    ip_text = "\n".join(local_addresses()) or "Sin IP de red. Usa cable USB."
    label(ip_text, 16, "#e1eaf0")
    label(f"Puerto del celular: {receiver.phone_port} · Cemu: 127.0.0.1:{receiver.dsu_port}", 10)
    status = label("Esperando al celular", 13, "#e1eaf0")
    cemu = label("Cemu: esperando suscripción DSU", 11)
    label("Wi-Fi: conecta la PC al hotspot del celular.\nUSB: ejecuta Conectar-USB.cmd y elige USB en la app.\nCemu → Input settings → Wii U GamePad → DSUController.\nDeja esta ventana abierta mientras juegas.", 11, justify="left")

    def copy():
        root.clipboard_clear()
        root.clipboard_append(f"IP: {ip_text}\nPuerto: {receiver.phone_port}\nPIN: {receiver.pin}")
    tk.Button(root, text="Copiar datos de conexión", command=copy, bg="#1d3f41", fg="#91f2df",
              relief="flat", padx=20, pady=9, font=("Segoe UI", 11)).pack(pady=12)

    def refresh():
        connected = receiver.peer is not None
        status.configure(text=f"{receiver.phone_name} · {'recibiendo controles' if receiver.input_active else 'sin entradas'}" if connected else "Esperando al celular",
                         fg="#71e1d1" if connected else "#e1eaf0")
        cemu.configure(text="Cemu: suscripción DSU activa" if receiver.cemu_active else "Cemu: esperando suscripción DSU")
        root.after(500, refresh)

    def close():
        future = asyncio.run_coroutine_threadsafe(receiver.close(), loop)
        with contextlib.suppress(Exception):
            future.result(timeout=3)
        loop.call_soon_threadsafe(loop.stop)
        root.destroy()
    root.protocol("WM_DELETE_WINDOW", close)
    refresh()
    root.mainloop()


async def headless(receiver):
    await receiver.start()
    try:
        await asyncio.Event().wait()
    finally:
        await receiver.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--headless", action="store_true")
    parser.add_argument("--pin", default=f"{secrets.randbelow(1_000_000):06d}")
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--phone-port", type=int, default=26761)
    parser.add_argument("--dsu-port", type=int, default=26760)
    args = parser.parse_args()
    if len(args.pin) != 6 or not args.pin.isascii() or not args.pin.isdigit():
        parser.error("PIN must contain six digits")
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
    receiver = Receiver(args.pin, args.host, args.phone_port, args.dsu_port)
    try:
        if args.headless:
            asyncio.run(headless(receiver))
        else:
            run_gui(receiver)
    except KeyboardInterrupt:
        pass
    except OSError as exc:
        LOG.error("No se pudo iniciar. ¿Hay otro receptor usando el puerto? %s", exc)
        raise SystemExit(1) from exc


if __name__ == "__main__":
    main()
