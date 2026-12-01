import os
import select
import socket
import struct
import subprocess
import sys
import time
import zlib


ISO_PATH = "build/os-shell.iso"
MON_SOCK = "/tmp/qemu-mon.sock"
PPM_PATH = "/tmp/qemu-boot.ppm"
PNG_PATH = "assets/qemu-boot.png"


def read_until(fd, marker, deadline, buf, start_idx=0):
    while marker not in buf[start_idx:]:
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise TimeoutError(f"Timed out waiting for {marker!r}.\nOutput:\n{buf}")
        ready, _, _ = select.select([fd], [], [], min(0.2, remaining))
        if not ready:
            continue
        chunk = os.read(fd, 4096)
        if not chunk:
            raise RuntimeError(f"QEMU exited before {marker!r}.\nOutput:\n{buf}")
        buf += chunk.decode("utf-8", errors="replace")
    return buf


def send_cmd(proc, fd, cmd, deadline, buf):
    start_idx = len(buf)
    os.write(proc.stdin.fileno(), (cmd + "\r").encode("ascii"))
    return read_until(fd, "shell> ", deadline, buf, start_idx=start_idx)


def ppm_to_png(ppm_path, png_path):
    with open(ppm_path, "rb") as f:
        data = f.read()

    idx = 0
    tokens = []
    while len(tokens) < 4:
        while idx < len(data) and data[idx] in b" \t\r\n":
            idx += 1
        if data[idx:idx + 1] == b"#":
            while idx < len(data) and data[idx:idx + 1] != b"\n":
                idx += 1
            continue
        start = idx
        while idx < len(data) and data[idx] not in b" \t\r\n":
            idx += 1
        tokens.append(data[start:idx])

    magic, width_b, height_b, maxval_b = tokens
    if magic != b"P6" or int(maxval_b) != 255:
        raise ValueError(f"Unsupported PPM header: {tokens!r}")

    width = int(width_b)
    height = int(height_b)
    idx += 1
    pixels = data[idx:idx + width * height * 3]

    raw = bytearray()
    stride = width * 3
    for y in range(height):
        raw.append(0)
        raw.extend(pixels[y * stride:(y + 1) * stride])

    def png_chunk(chunk_type, payload):
        crc = zlib.crc32(chunk_type + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + chunk_type + payload + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    compressed = zlib.compress(bytes(raw), level=9)
    png_bytes = (
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", ihdr)
        + png_chunk(b"IDAT", compressed)
        + png_chunk(b"IEND", b"")
    )

    os.makedirs(os.path.dirname(png_path), exist_ok=True)
    with open(png_path, "wb") as f:
        f.write(png_bytes)


def main():
    for path in (MON_SOCK, PPM_PATH):
        if os.path.exists(path):
            os.unlink(path)

    proc = subprocess.Popen(
        [
            "qemu-system-x86_64",
            "-cdrom",
            ISO_PATH,
            "-m",
            "128M",
            "-vga",
            "std",
            "-display",
            "vnc=127.0.0.1:0",
            "-serial",
            "stdio",
            "-monitor",
            f"unix:{MON_SOCK},server,nowait",
            "-no-reboot",
        ],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )

    deadline = time.monotonic() + 20.0
    fd = proc.stdout.fileno()
    buf = ""

    try:
        buf = read_until(fd, "shell> ", deadline, buf)
        buf = send_cmd(proc, fd, "sysinfo", deadline, buf)
        buf = send_cmd(proc, fd, "ls", deadline, buf)
        buf = send_cmd(proc, fd, "cat readme.txt", deadline, buf)
        buf = send_cmd(proc, fd, "ps", deadline, buf)
        time.sleep(0.3)

        sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        sock.connect(MON_SOCK)
        sock.sendall(f"screendump {PPM_PATH}\n".encode("ascii"))
        time.sleep(0.5)
        sock.close()

        ppm_to_png(PPM_PATH, PNG_PATH)

        os.write(proc.stdin.fileno(), b"exit\r")
        proc.wait(timeout=5)
    finally:
        if proc.poll() is None:
            proc.kill()
            proc.wait()

    print(f"Captured {PNG_PATH}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
