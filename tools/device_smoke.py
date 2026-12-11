"""Launch before integration_test/usb_test.dart; inspect real DSU wire packets.

This subscriber replaces Cemu only for automated transport verification.
"""
import asyncio
import json
from pathlib import Path
import socket
import struct
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from receiver.dsu import BUTTONS, BUTTONS_1, BUTTONS_2, DATA, DsuCodec
from receiver.server import Receiver


async def main():
    receiver = Receiver("654321", "127.0.0.1")
    await receiver.start()
    udp = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    udp.bind(("127.0.0.1", 0))
    udp.setblocking(False)
    loop = asyncio.get_running_loop()
    codec = DsuCodec(4321)
    seen = set()
    simultaneous = False
    motion = False
    motion_samples = set()
    neutral = False
    connected = False
    last_subscribe = 0
    deadline = loop.time() + 900
    try:
        print("READY: USB test receiver PIN 654321", flush=True)
        while loop.time() < deadline:
            if loop.time() - last_subscribe > 1:
                await loop.sock_sendto(udp, codec.packet(DATA, b"\x01\x00" + bytes(6), b"DSUC"), ("127.0.0.1", receiver.dsu_port))
                last_subscribe = loop.time()
            raw = await asyncio.wait_for(loop.sock_recv(udp, 256), 2)
            _, body = codec.decode(raw, b"DSUS")
            pressed = {name for name, bit in BUTTONS_1.items() if body[16] & (1 << bit)}
            pressed |= {name for name, bit in BUTTONS_2.items() if body[17] & (1 << bit)}
            if body[18]: pressed.add("HOME")
            seen |= pressed
            simultaneous |= {"A", "ZL"} <= pressed and body[20] > 170 and body[22] < 90
            if receiver.input_active and receiver.pad.motion_us > 0:
                motion_samples.add(struct.unpack_from("<Q", body, 48)[0])
                motion |= len(motion_samples) > 3 and sum(v*v for v in struct.unpack_from("<3f", body, 56)) > .25
            if receiver.peer:
                connected = True
            elif connected and seen:
                neutral = not any(body[16:20]) and body[20:24] == bytes([128] * 4)
                if neutral:
                    break
        report = {"all_buttons": seen >= BUTTONS, "buttons_seen": sorted(seen),
                  "four_fingers_to_dsu": simultaneous, "sensor_data": motion,
                  "neutral_after_disconnect": neutral, "phone_frames": receiver.frames}
        output = Path("artifacts/device-smoke.json")
        output.parent.mkdir(exist_ok=True)
        output.write_text(json.dumps(report, indent=2), encoding="utf-8")
        print(json.dumps(report, indent=2), flush=True)
        return 0 if all(report[k] for k in ("all_buttons", "four_fingers_to_dsu", "sensor_data", "neutral_after_disconnect")) else 1
    finally:
        udp.close()
        await receiver.close()


if __name__ == "__main__":
    raise SystemExit(asyncio.run(main()))
