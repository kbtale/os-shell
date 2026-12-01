[BITS 64]

section .text
global kernel_main
extern console_init
extern console_write_line
extern memory_init
extern interrupt_init
extern sysinfo_init
extern fs_init
extern process_init
extern drivers_init
extern shell_init

kernel_main:
    push rbp
    mov rbp, rsp

    mov [multiboot_info], rdi

    call console_init
    call memory_init
    call interrupt_init
    call sysinfo_init
    call fs_init
    call process_init
    call drivers_init
    call shell_init

.halt_loop:
    cli
    hlt
    jmp .halt_loop

section .bss
multiboot_info resq 1
