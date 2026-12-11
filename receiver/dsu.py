"""DSU v1001 wire format. No drivers and no third-party dependencies.

Reference: https://v1993.github.io/cemuhook-protocol/
Nintendo face buttons are mapped by physical position, not Xbox names.
"""
from __future__ import annotations

import math
import secrets
import struct
import zlib
from dataclasses import dataclass, field

VERSION, INFO, DATA = 0x100000, 0x100001, 0x100002
MAC = bytes.fromhex("02 43 57 49 49 56")
BUTTONS_1 = {"MINUS": 0, "L3": 1, "R3": 2, "PLUS": 3,
             "UP": 4, "RIGHT": 5, "DOWN": 6, "LEFT": 7}
BUTTONS_2 = {"ZL": 0, "ZR": 1, "L": 2, "R": 3,
             "X": 4, "A": 5, "B": 6, "Y": 7}
BUTTONS = set(BUTTONS_1) | set(BUTTONS_2) | {"HOME"}


@dataclass
class Pad:
    buttons: set[str] = field(default_factory=set)
    sticks: list[float] = field(default_factory=lambda: [0.0] * 4)
    accel: list[float] = field(default_factory=lambda: [0.0, 0.0, 1.0])
    gyro: list[float] = field(default_factory=lambda: [0.0] * 3)
    motion_us: int = 0

    @classmethod
    def from_json(cls, data: dict) -> Pad:
        def vector(name: str, count: int, limit: float) -> list[float]:
            values = data.get(name)
            if not isinstance(values, list) or len(values) != count:
                raise ValueError(f"Invalid {name}")
            result = []
            for value in values:
                if type(value) not in (float, int) or not math.isfinite(value):
                    raise ValueError(f"Invalid {name} number")
                result.append(max(-limit, min(limit, float(value))))
            return result
        buttons = data.get("buttons")
        if not isinstance(buttons, list) or len(buttons) > len(BUTTONS):
            raise ValueError("Invalid buttons")
        if any(not isinstance(b, str) or b not in BUTTONS for b in buttons):
            raise ValueError("Unknown button")
        timestamp = data.get("motion_us", 0)
        if type(timestamp) is not int or not 0 <= timestamp < 2**63:
            raise ValueError("Invalid sensor timestamp")
        return cls(set(buttons), vector("sticks", 4, 1), vector("accel", 3, 32),
                   vector("gyro", 3, 4000), timestamp)


class DsuCodec:
    def __init__(self, server_id: int | None = None):
        self.server_id = server_id if server_id is not None else secrets.randbits(32)

    def packet(self, kind: int, body: bytes, magic: bytes = b"DSUS") -> bytes:
        result = bytearray(struct.pack("<4sHHIII", magic, 1001, len(body) + 4,
                                       0, self.server_id, kind) + body)
        struct.pack_into("<I", result, 8, zlib.crc32(result))
        return bytes(result)

    @staticmethod
    def decode(raw: bytes, magic: bytes = b"DSUC") -> tuple[int, bytes]:
        if len(raw) < 20:
            raise ValueError("Short packet")
        signature, version, size, crc, _, kind = struct.unpack_from("<4sHHIII", raw)
        if signature != magic or version > 1001 or size < 4 or len(raw) < size + 16:
            raise ValueError("Invalid header")
        packet = bytearray(raw[:size + 16])
        struct.pack_into("<I", packet, 8, 0)
        if zlib.crc32(packet) != crc:
            raise ValueError("Invalid CRC32")
        return kind, raw[20:size + 16]

    @staticmethod
    def info(slot: int = 0) -> bytes:
        # Slot 0 is a stable virtual device. With no phone it reports neutral.
        if slot != 0:
            return bytes([slot]) + bytes(10)
        return struct.pack("<BBBB6sB", 0, 2, 2, 0, MAC, 0)

    def pad_packet(self, pad: Pad, sequence: int, timestamp: int) -> bytes:
        data = bytearray(80)
        data[:11] = self.info()
        data[11] = 1
        struct.pack_into("<I", data, 12, sequence & 0xFFFFFFFF)
        data[16] = sum(1 << bit for name, bit in BUTTONS_1.items() if name in pad.buttons)
        data[17] = sum(1 << bit for name, bit in BUTTONS_2.items() if name in pad.buttons)
        data[18] = int("HOME" in pad.buttons)
        # Cemu exposes Touch but not the DSU home bit. Mirror HOME to Touch.
        data[19] = data[18]
        data[20:24] = bytes(max(0, min(255, round((value + 1) * 127.5))) for value in pad.sticks)
        analog = ["LEFT", "DOWN", "RIGHT", "UP", "Y", "B", "A", "X", "R", "L", "ZR", "ZL"]
        data[24:36] = bytes(255 if name in pad.buttons else 0 for name in analog)
        struct.pack_into("<Q6f", data, 48, timestamp, *pad.accel, *pad.gyro)
        return self.packet(DATA, data)
