import asyncio
import json
import math
import socket
import struct
import unittest
import zlib

from receiver.dsu import BUTTONS, DATA, INFO, MAC, VERSION, DsuCodec, Pad
from receiver.server import Receiver


def state(seq=1, **kwargs):
    result = dict(type="state", seq=seq, buttons=["A", "ZL"], sticks=[1, -1, .5, 0],
                  accel=[.1, .2, .9], gyro=[12, -8, 3], motion_us=12345678)
    result.update(kwargs)
    return result


class WireTests(unittest.TestCase):
    def setUp(self):
        self.codec = DsuCodec(123)

    def test_crc_length_and_motion_layout(self):
        packet = self.codec.pad_packet(Pad.from_json(state()), 42, 999999)
        self.assertEqual(len(packet), 100)
        magic, version, size, crc = struct.unpack_from("<4sHHI", packet)
        self.assertEqual((magic, version, size), (b"DSUS", 1001, 84))
        zeroed = bytearray(packet)
        zeroed[8:12] = bytes(4)
        self.assertEqual(zlib.crc32(zeroed), crc)
        kind, body = self.codec.decode(packet, b"DSUS")
        self.assertEqual(kind, DATA)
        self.assertEqual(body[17], 0b00100001)  # circle/A and ZL
        self.assertEqual(body[20:24], bytes([255, 0, 191, 128]))
        self.assertEqual(body[35], 255)
        self.assertEqual(struct.unpack_from("<Q", body, 48)[0], 999999)
        self.assertAlmostEqual(struct.unpack_from("<f", body, 68)[0], 12)

    def test_each_button_has_its_own_bit_and_home_is_mappable(self):
        seen = set()
        for button in BUTTONS:
            _, body = self.codec.decode(self.codec.pad_packet(Pad(buttons={button}), 1, 1), b"DSUS")
            self.assertNotIn(body[16:20], seen)
            seen.add(body[16:20])
        _, body = self.codec.decode(self.codec.pad_packet(Pad(buttons={"HOME"}), 1, 1), b"DSUS")
        self.assertEqual(body[18:20], b"\x01\x01")

    def test_reject_invalid_crc_truncation_and_untrusted_values(self):
        packet = self.codec.packet(VERSION, b"", b"DSUC")
        with self.assertRaises(ValueError):
            self.codec.decode(packet[:-1])
        with self.assertRaises(ValueError):
            self.codec.decode(packet[:12] + b"BAD!" + packet[16:])
        for values in ([math.nan, 0, 0, 0], [math.inf, 0, 0, 0], [True, 0, 0, 0]):
            with self.assertRaises(ValueError):
                Pad.from_json(state(sticks=values))
        for buttons in (["EVIL"], [{}], "A"):
            with self.assertRaises(ValueError):
                Pad.from_json(state(buttons=buttons))


class ReceiverTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.server = Receiver("123456", "127.0.0.1", 0, 0)
        await self.server.start()
        self.udp = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.udp.bind(("127.0.0.1", 0))
        self.udp.setblocking(False)
        self.codec = DsuCodec(789)
        self.connections = []

    async def asyncTearDown(self):
        for writer in self.connections:
            writer.close()
            await writer.wait_closed()
        await self.server.close()
        self.udp.close()

    async def phone(self, pin="123456"):
        reader, writer = await asyncio.open_connection("127.0.0.1", self.server.phone_port)
        self.connections.append(writer)
        writer.write(json.dumps(dict(type="hello", v=1, pin=pin)).encode() + b"\n")
        await writer.drain()
        response = json.loads(await asyncio.wait_for(reader.readline(), 1))
        return reader, writer, response

    async def udp_send(self, kind, payload):
        await asyncio.get_running_loop().sock_sendto(self.udp, self.codec.packet(kind, payload, b"DSUC"),
            ("127.0.0.1", self.server.dsu_port))

    async def udp_read(self):
        packet = await asyncio.wait_for(asyncio.get_running_loop().sock_recv(self.udp, 256), 1)
        return self.codec.decode(packet, b"DSUS")

    async def test_version_and_all_four_slots(self):
        await self.udp_send(VERSION, b"")
        self.assertEqual(await self.udp_read(), (VERSION, struct.pack("<H", 1001)))
        await self.udp_send(INFO, struct.pack("<i4B", 4, 0, 1, 2, 3))
        reports = [await self.udp_read() for _ in range(4)]
        self.assertEqual([body[0] for _, body in reports], [0, 1, 2, 3])
        self.assertEqual([body[1] for _, body in reports], [2, 0, 0, 0])

    async def test_pin_and_single_player_ownership(self):
        _, _, bad = await self.phone("000000")
        self.assertEqual(bad["type"], "error")
        reader, writer, good = await self.phone()
        self.assertEqual(good["type"], "welcome")
        _, _, busy = await self.phone()
        self.assertIn("otro celular", busy["message"])
        writer.write(json.dumps(dict(type="ping", sent=7)).encode() + b"\n")
        response = json.loads(await reader.readline())
        self.assertEqual((response["type"], response["sent"]), ("pong", 7))

    async def test_phone_to_dsu_and_watchdog_releases_held_buttons(self):
        reader, writer, _ = await self.phone()
        await self.udp_send(DATA, b"\x01\x00" + bytes(6))
        writer.write(json.dumps(state()).encode() + b"\n")
        self.assertEqual(json.loads(await reader.readline())["type"], "ack")
        for _ in range(10):
            _, body = await self.udp_read()
            if body[17]:
                break
        self.assertEqual(body[17], 33)
        self.assertEqual(body[20:22], bytes([255, 0]))
        # The socket stays connected but stops delivering input.
        await asyncio.sleep(.42)
        while True:
            _, body = await self.udp_read()
            if not any(body[16:20]):
                break
        self.assertEqual(body[20:24], bytes([128] * 4))
        self.assertEqual(struct.unpack_from("<3f", body, 68), (0, 0, 0))

    async def test_invalid_state_releases_player_and_allows_reconnect(self):
        reader, writer, _ = await self.phone()
        writer.write(json.dumps(state(sticks=["bad"] * 4)).encode() + b"\n")
        self.assertEqual(await asyncio.wait_for(reader.readline(), 1), b"")
        _, _, response = await self.phone()
        self.assertEqual(response["type"], "welcome")

    async def test_receiver_shutdown_sends_final_neutral_packet(self):
        reader, writer, _ = await self.phone()
        await self.udp_send(DATA, b"\x01\x00" + bytes(6))
        writer.write(json.dumps(state()).encode() + b"\n")
        await reader.readline()
        while True:
            _, body = await self.udp_read()
            if body[17]:
                break
        previous = struct.unpack_from("<I", body, 12)[0]
        await self.server.close()
        _, neutral = await self.udp_read()
        self.assertFalse(any(neutral[16:20]))
        self.assertEqual(neutral[20:24], bytes([128] * 4))
        self.assertGreater(struct.unpack_from("<I", neutral, 12)[0], previous)

    async def test_mac_subscription_filter_and_expiry(self):
        await self.udp_send(DATA, b"\x02\x00" + bytes(6))
        with self.assertRaises(TimeoutError):
            await asyncio.wait_for(asyncio.get_running_loop().sock_recv(self.udp, 256), .06)
        await self.udp_send(DATA, b"\x02\x00" + MAC)
        kind, _ = await self.udp_read()
        self.assertEqual(kind, DATA)
        self.assertTrue(self.server.cemu_active)
        for sub in self.server.subscribers.values():
            sub.expires = 0
        await asyncio.sleep(.04)
        self.assertFalse(self.server.cemu_active)


if __name__ == "__main__":
    unittest.main()
