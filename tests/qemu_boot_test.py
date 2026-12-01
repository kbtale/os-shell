import os
import select
import subprocess
import sys
import time


ISO_PATH = "build/os-shell.iso"
TOTAL_TIMEOUT = 15.0


def read_until(fd, marker, deadline, buf, start_idx=0):
    while marker not in buf[start_idx:]:
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise TimeoutError(f"Timed out waiting for {marker!r}.\nOutput so far:\n{buf}")
        ready, _, _ = select.select([fd], [], [], min(0.2, remaining))
        if not ready:
            continue
        chunk = os.read(fd, 4096)
        if not chunk:
            raise RuntimeError(f"QEMU exited before {marker!r} appeared.\nOutput:\n{buf}")
        buf += chunk.decode("utf-8", errors="replace")
    return buf


def run_command(proc, fd, cmd, expected_substrings, deadline, buf):
    start_idx = len(buf)
    os.write(proc.stdin.fileno(), (cmd + "\r").encode("ascii"))
    buf = read_until(fd, "shell> ", deadline, buf, start_idx=start_idx)
    segment = buf[start_idx:]
    for expected in expected_substrings:
        if expected not in segment:
            raise AssertionError(
                f"Command {cmd!r} missing {expected!r}.\nSegment:\n{segment}\nFull output:\n{buf}"
            )
    return buf


def main():
    if not os.path.exists(ISO_PATH):
        print(f"Missing ISO: {ISO_PATH}", file=sys.stderr)
        return 1

    proc = subprocess.Popen(
        [
            "qemu-system-x86_64",
            "-cdrom",
            ISO_PATH,
            "-m",
            "128M",
            "-display",
            "none",
            "-serial",
            "stdio",
            "-monitor",
            "none",
            "-no-reboot",
        ],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )

    deadline = time.monotonic() + TOTAL_TIMEOUT
    fd = proc.stdout.fileno()
    buf = ""

    try:
        buf = read_until(fd, "shell> ", deadline, buf)
        buf = run_command(proc, fd, "help", ["Available commands:", "sysinfo"], deadline, buf)
        buf = run_command(proc, fd, "echo hello os-shell", ["hello os-shell"], deadline, buf)
        buf = run_command(proc, fd, "sysinfo", ["OS Shell x86-64", "CPU:", "Heap:", "Uptime:"], deadline, buf)
        buf = run_command(proc, fd, "ls", ["readme.txt"], deadline, buf)
        buf = run_command(proc, fd, "cat readme.txt", ["Welcome to OS Shell"], deadline, buf)
        buf = run_command(proc, fd, "mkdir demo", ["Created directory: demo"], deadline, buf)
        buf = run_command(proc, fd, "ls", ["readme.txt", "demo/"], deadline, buf)
        buf = run_command(proc, fd, "ps", ["kernel", "shell"], deadline, buf)

        exit_start = len(buf)
        os.write(proc.stdin.fileno(), b"exit\r")
        buf = read_until(fd, "Shutting down OS Shell...", deadline, buf, start_idx=exit_start)

        remaining = max(0.5, deadline - time.monotonic())
        proc.wait(timeout=remaining)
        if proc.returncode != 0:
            raise AssertionError(f"QEMU exited with code {proc.returncode}.\nOutput:\n{buf}")
    finally:
        if proc.poll() is None:
            proc.kill()
            proc.wait()

    print("QEMU boot and shell integration test passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
