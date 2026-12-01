#!/bin/sh
set -eu

HEADLESS=0
if [ "${1:-}" = "--headless" ]; then
    HEADLESS=1
    shift
fi

ISO_PATH="${1:-build/os-shell.iso}"
if [ ! -f "$ISO_PATH" ]; then
    echo "ISO not found: $ISO_PATH" >&2
    exit 1
fi

if [ "$HEADLESS" -eq 1 ]; then
    exec qemu-system-x86_64 -cdrom "$ISO_PATH" -m 128M -display none -serial stdio -monitor none -no-reboot
else
    exec qemu-system-x86_64 -cdrom "$ISO_PATH" -m 128M -serial stdio -no-reboot
fi
