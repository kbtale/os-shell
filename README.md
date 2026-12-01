# OS Shell

A from-scratch x86-64 hobby operating system and interactive command shell written in NASM assembly, packaged as a bootable Multiboot2 GRUB2 ISO.

<img width="719" height="420" alt="image" src="https://github.com/user-attachments/assets/5fc823b2-6ddb-45e1-a389-a63791de14c7" />

## Architecture

```mermaid
flowchart LR
    GRUB["GRUB2 Multiboot2"] --> PM["32-bit Protected Mode (_start)"]
    PM --> LM["64-bit Long Mode (0..64 MiB Identity Paging)"]
    LM --> KMAIN["kernel_main"]
    KMAIN --> IO["IDT / PIC / 100 Hz PIT / PS2 / COM1 Serial"]
    KMAIN --> MEM["16 MiB Heap Allocator (memory.asm)"]
    KMAIN --> VFS["In-Memory VFS (filesystem.asm)"]
    KMAIN --> PROC["Process Table (process.asm)"]
    KMAIN --> INFO["CPUID & Uptime (sysinfo.asm)"]
    IO --> SHELL["Interactive Shell (shell.asm)"]
    MEM --> SHELL
    VFS --> SHELL
    PROC --> SHELL
    INFO --> SHELL
```

## Memory Map

| Address Range | Size | Purpose |
|---|---|---|
| `0x00000000` - `0x03FFFFFF` | 64 MiB | Identity-mapped kernel space (32 x 2 MiB huge pages in `pd_table`) |
| `0x000B8000` - `0x000B8FA0` | 4 KiB | VGA text-mode framebuffer (80x25, mirrored to COM1 `0x3F8`) |
| `0x00100000`+ | Kernel ELF | Multiboot2 header, `.text`, `.rodata`, `.data`, zeroed `.bss`, 16 KiB stack |
| `0x01000000` - `0x02000000` | 16 MiB | Dynamic kernel heap (`HEAP_START` to `HEAP_END`, 16-byte aligned blocks) |

## Quick Start

### 1-Command Docker Build and Headless QEMU Test

```bash
docker build -t os-shell-builder . && docker run --rm -v "$(pwd):/workspace" os-shell-builder make test
```

### Build and Boot Locally (Linux / macOS)

Requires `nasm`, `binutils` (`ld`), `grub-pc-bin`, `grub-common`, `xorriso`, `mtools`, `qemu-system-x86_64`, `make`, and `python3`.

```bash
make iso
make run
```

For headless serial mode:

```bash
make run-headless
```

### Boot on Windows

After building `build/os-shell.iso` with Docker:

```bat
run.bat
```

## Interactive Shell Commands

| Command | Description |
|---|---|
| `help` | Display the list of available shell commands |
| `clear` | Clear the VGA screen and reset the cursor |
| `echo <text>` | Print text to the console |
| `ls` | List files and directories in the current VFS directory |
| `mkdir <dir>` | Create a directory in the in-memory VFS |
| `touch <file>` | Create an empty file in the in-memory VFS |
| `write <file> <text>` | Create or overwrite a file with text content |
| `cat <file>` | Print the contents of a file |
| `rm <name>` | Remove a file or empty directory |
| `ps` | List active kernel and shell processes |
| `kill <pid>` | Terminate a non-kernel process by PID |
| `sysinfo` | Display CPUID brand/vendor, live heap usage, and PIT uptime |
| `mem` | Display live heap total, used, and free bytes |
| `uptime` | Display kernel uptime in seconds and 100 Hz PIT ticks |
| `exit` / `shutdown` | Power off QEMU via ACPI (`0x604`) and halt the CPU |

## Project Structure

- `boot/grub/grub.cfg`: GRUB2 Multiboot2 boot configuration
- `linker.ld`: 4 KiB-aligned ELF64 linker script pinning `.multiboot` first
- `src/bootloader/bootloader.asm`: Multiboot2 entry, `.bss` zeroing, 64 MiB huge-page tables, Long Mode switch
- `src/kernel/kernel.asm`: Subsystem initialization sequence and shell handoff
- `src/kernel/interrupt.asm`: Per-vector IDT stubs (`0..47`, `0x80`), PIC remapping, 100 Hz PIT timer, PS/2 Set-1 keyboard ring buffer
- `src/kernel/console.asm`: VGA text driver mirrored to COM1 serial (`0x3F8`) with keyboard + serial input
- `src/kernel/memory.asm`: Free-list heap allocator (`memory_alloc`, `memory_free`, `memory_get_stats`)
- `src/lib/`: String/integer utilities (`utils.asm`), in-memory VFS (`filesystem.asm`), process table (`process.asm`), CPUID/uptime (`sysinfo.asm`), and driver registry (`drivers.asm`)
- `src/shell/shell.asm`: Interactive command parser and live subsystem command handlers
- `tests/qemu_boot_test.py`: Automated headless QEMU boot and command integration test

## License

MIT
