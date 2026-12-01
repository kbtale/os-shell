@echo off
setlocal
set ISO_PATH=build\os-shell.iso
if not exist "%ISO_PATH%" (
    echo Error: %ISO_PATH% not found. Build the ISO first with Docker or make.
    exit /b 1
)
where qemu-system-x86_64 >nul 2>&1
if %errorlevel% equ 0 (
    qemu-system-x86_64 -cdrom "%ISO_PATH%" -m 128M -serial stdio -no-reboot
) else if exist "C:\Program Files\qemu\qemu-system-x86_64.exe" (
    "C:\Program Files\qemu\qemu-system-x86_64.exe" -cdrom "%ISO_PATH%" -m 128M -serial stdio -no-reboot
) else (
    echo Error: qemu-system-x86_64 not found in PATH or C:\Program Files\qemu\.
    exit /b 1
)
