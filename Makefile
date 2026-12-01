NASM ?= nasm
LD ?= ld
GRUB_MKRESCUE ?= grub-mkrescue
QEMU ?= qemu-system-x86_64
PYTHON ?= python3

SRC_DIR = src
BUILD_DIR = build
ISO_DIR = $(BUILD_DIR)/isofiles
KERNEL_ELF = $(BUILD_DIR)/kernel.elf
OS_ISO = $(BUILD_DIR)/os-shell.iso

NASM_FLAGS = -f elf64 -w+all
LD_FLAGS = -m elf_x86_64 -T linker.ld -nostdlib -z max-page-size=0x1000 --no-warn-rwx-segments

BOOTLOADER_SRC = $(wildcard $(SRC_DIR)/bootloader/*.asm)
KERNEL_SRC = $(wildcard $(SRC_DIR)/kernel/*.asm)
SHELL_SRC = $(wildcard $(SRC_DIR)/shell/*.asm)
LIB_SRC = $(wildcard $(SRC_DIR)/lib/*.asm)

BOOTLOADER_OBJ = $(patsubst $(SRC_DIR)/bootloader/%.asm,$(BUILD_DIR)/bootloader_%.o,$(BOOTLOADER_SRC))
KERNEL_OBJ = $(patsubst $(SRC_DIR)/kernel/%.asm,$(BUILD_DIR)/kernel_%.o,$(KERNEL_SRC))
SHELL_OBJ = $(patsubst $(SRC_DIR)/shell/%.asm,$(BUILD_DIR)/shell_%.o,$(SHELL_SRC))
LIB_OBJ = $(patsubst $(SRC_DIR)/lib/%.asm,$(BUILD_DIR)/lib_%.o,$(LIB_SRC))
ALL_OBJ = $(BOOTLOADER_OBJ) $(KERNEL_OBJ) $(SHELL_OBJ) $(LIB_OBJ)

.PHONY: all iso kernel run run-headless test clean

all: iso

iso: $(OS_ISO)

kernel: $(KERNEL_ELF)

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(BUILD_DIR)/bootloader_%.o: $(SRC_DIR)/bootloader/%.asm | $(BUILD_DIR)
	$(NASM) $(NASM_FLAGS) -o $@ $<

$(BUILD_DIR)/kernel_%.o: $(SRC_DIR)/kernel/%.asm | $(BUILD_DIR)
	$(NASM) $(NASM_FLAGS) -o $@ $<

$(BUILD_DIR)/shell_%.o: $(SRC_DIR)/shell/%.asm | $(BUILD_DIR)
	$(NASM) $(NASM_FLAGS) -o $@ $<

$(BUILD_DIR)/lib_%.o: $(SRC_DIR)/lib/%.asm | $(BUILD_DIR)
	$(NASM) $(NASM_FLAGS) -o $@ $<

$(KERNEL_ELF): $(ALL_OBJ) linker.ld
	$(LD) $(LD_FLAGS) -o $@ $(ALL_OBJ)

$(OS_ISO): $(KERNEL_ELF) boot/grub/grub.cfg
	rm -rf $(ISO_DIR)
	mkdir -p $(ISO_DIR)/boot/grub
	cp $(KERNEL_ELF) $(ISO_DIR)/boot/kernel.elf
	cp boot/grub/grub.cfg $(ISO_DIR)/boot/grub/grub.cfg
	$(GRUB_MKRESCUE) -o $@ $(ISO_DIR)

run: $(OS_ISO)
	sh scripts/run-qemu.sh $(OS_ISO)

run-headless: $(OS_ISO)
	sh scripts/run-qemu.sh --headless $(OS_ISO)

test: $(OS_ISO)
	$(PYTHON) tests/qemu_boot_test.py

clean:
	rm -rf $(BUILD_DIR)
