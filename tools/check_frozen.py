"""Smoke-test the shipped .exe as a separate process, without opening a console."""
import json
from pathlib import Path
import socket
import struct
import subprocess
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from receiver.dsu import DATA, VERSION, DsuCodec

exe = Path(__file__).resolve().parents[1] / "dist/ControlWiiv-Receptor.exe"
process = subprocess.Popen([str(exe), "--headless", "--host", "127.0.0.1", "--pin", "123456",
                            "--phone-port", "26763", "--dsu-port", "26762"],
                           creationflags=subprocess.CREATE_NO_WINDOW)
try:
    deadline = time.monotonic() + 30
    while True:
        if process.poll() is not None:
            raise RuntimeError(f"Packaged receiver exited with {process.returncode}")
        try:
            phone = socket.create_connection(("127.0.0.1", 26763), timeout=1)
            break
        except OSError:
            if time.monotonic() > deadline:
                raise TimeoutError("Packaged receiver did not start")
            time.sleep(.2)
    with phone, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp:
        reader = phone.makefile("rb")
        phone.sendall(b'{"type":"hello","v":1,"pin":"123456"}\n')
        assert json.loads(reader.readline())["type"] == "welcome"
        codec = DsuCodec(321)
        udp.settimeout(2)
        udp.sendto(codec.packet(VERSION, b"", b"DSUC"), ("127.0.0.1", 26762))
        assert codec.decode(udp.recv(256), b"DSUS") == (VERSION, struct.pack("<H", 1001))
        udp.sendto(codec.packet(DATA, b"\x01\x00" + bytes(6), b"DSUC"), ("127.0.0.1", 26762))
        kind, body = codec.decode(udp.recv(256), b"DSUS")
        assert kind == DATA and len(body) == 80
        assert body[20:24] == bytes([128] * 4)
    print("PASS: packaged Windows receiver starts, authenticates and publishes valid DSU")
finally:
    # PyInstaller one-file has a bootloader parent and a runtime child.
    # Terminate the whole process tree so the child does not keep the .exe locked.
    subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    try:
        process.wait(timeout=5)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
