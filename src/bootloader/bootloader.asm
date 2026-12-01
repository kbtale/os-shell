[BITS 32]

section .multiboot
align 8
mb_header_start:
    dd 0xE85250D6
    dd 0
    dd mb_header_end - mb_header_start
    dd -(0xE85250D6 + 0 + (mb_header_end - mb_header_start))
    dw 0
    dw 0
    dd 8
mb_header_end:

section .bss
align 16
stack_bottom:
    resb 16384
stack_top:

align 4096
pml4_table:
    resb 4096
pdpt_table:
    resb 4096
pd_table:
    resb 4096

section .data
align 8
multiboot_ptr:
    dd 0

align 8
gdt64:
    dq 0
.code: equ $ - gdt64
    dq (1 << 43) | (1 << 44) | (1 << 47) | (1 << 53)
.data: equ $ - gdt64
    dq (1 << 41) | (1 << 44) | (1 << 47)
.pointer:
    dw $ - gdt64 - 1
    dq gdt64

section .text
global _start
extern kernel_main
extern bss_start
extern bss_end

_start:
    cli
    mov edx, ebx

    mov edi, bss_start
    mov ecx, bss_end
    sub ecx, edi
    xor eax, eax
    cld
    rep stosb

    mov esp, stack_top
    mov [multiboot_ptr], edx

    push 0
    popf

    pushfd
    pop eax
    mov ecx, eax
    xor eax, 1 << 21
    push eax
    popfd
    pushfd
    pop eax
    push ecx
    popfd
    xor eax, ecx
    jz no_cpuid

    mov eax, 0x80000000
    cpuid
    cmp eax, 0x80000001
    jb no_long_mode

    mov eax, 0x80000001
    cpuid
    test edx, 1 << 29
    jz no_long_mode

    mov eax, pdpt_table
    or eax, 0x03
    mov [pml4_table], eax
    mov dword [pml4_table + 4], 0

    mov eax, pd_table
    or eax, 0x03
    mov [pdpt_table], eax
    mov dword [pdpt_table + 4], 0

    xor ecx, ecx
.map_pd_loop:
    mov eax, ecx
    shl eax, 21
    or eax, 0x83
    mov [pd_table + ecx * 8], eax
    mov dword [pd_table + ecx * 8 + 4], 0
    inc ecx
    cmp ecx, 32
    jne .map_pd_loop

    mov eax, cr4
    or eax, 1 << 5
    mov cr4, eax

    mov ecx, 0xC0000080
    rdmsr
    or eax, 1 << 8
    wrmsr

    mov eax, pml4_table
    mov cr3, eax

    mov eax, cr0
    or eax, 1 << 31
    mov cr0, eax

    lgdt [gdt64.pointer]
    jmp gdt64.code:long_mode_start

no_cpuid:
    mov al, '1'
    jmp boot_error

no_long_mode:
    mov al, '2'
    jmp boot_error

boot_error:
    mov dword [0xB8000], 0x4F524F45
    mov dword [0xB8004], 0x4F3A4F52
    mov dword [0xB8008], 0x4F204F20
    mov byte [0xB800A], al
    hlt
    jmp boot_error

[BITS 64]
long_mode_start:
    mov ax, gdt64.data
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax

    mov rsp, stack_top
    and rsp, -16

    mov edi, [multiboot_ptr]
    call kernel_main

.halt_loop:
    cli
    hlt
    jmp .halt_loop
