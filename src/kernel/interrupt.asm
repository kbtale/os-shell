[BITS 64]
[GLOBAL interrupt_init]
[GLOBAL interrupt_enable]
[GLOBAL interrupt_disable]
[GLOBAL interrupt_get_ticks]
[GLOBAL keyboard_poll_char]

extern console_write_string
extern console_write_char

section .text

%macro ISR_NOERR 1
isr_stub_%1:
    push qword 0
    push qword %1
    jmp isr_common_stub
%endmacro

%macro ISR_ERR 1
isr_stub_%1:
    push qword %1
    jmp isr_common_stub
%endmacro

%macro IRQ_STUB 2
irq_stub_%1:
    push qword 0
    push qword %2
    jmp irq_common_stub
%endmacro

ISR_NOERR 0
ISR_NOERR 1
ISR_NOERR 2
ISR_NOERR 3
ISR_NOERR 4
ISR_NOERR 5
ISR_NOERR 6
ISR_NOERR 7
ISR_ERR 8
ISR_NOERR 9
ISR_ERR 10
ISR_ERR 11
ISR_ERR 12
ISR_ERR 13
ISR_ERR 14
ISR_NOERR 15
ISR_NOERR 16
ISR_ERR 17
ISR_NOERR 18
ISR_NOERR 19
ISR_NOERR 20
ISR_ERR 21
ISR_NOERR 22
ISR_NOERR 23
ISR_NOERR 24
ISR_NOERR 25
ISR_NOERR 26
ISR_NOERR 27
ISR_NOERR 28
ISR_ERR 29
ISR_ERR 30
ISR_NOERR 31

IRQ_STUB 0, 32
IRQ_STUB 1, 33
IRQ_STUB 2, 34
IRQ_STUB 3, 35
IRQ_STUB 4, 36
IRQ_STUB 5, 37
IRQ_STUB 6, 38
IRQ_STUB 7, 39
IRQ_STUB 8, 40
IRQ_STUB 9, 41
IRQ_STUB 10, 42
IRQ_STUB 11, 43
IRQ_STUB 12, 44
IRQ_STUB 13, 45
IRQ_STUB 14, 46
IRQ_STUB 15, 47

interrupt_init:
    push rbp
    mov rbp, rsp

    mov qword [pit_ticks], 0
    mov qword [kb_head], 0
    mov qword [kb_tail], 0
    mov byte [kb_shift], 0
    mov byte [kb_caps], 0

    call setup_idt
    lidt [idtr]
    call init_pic
    call init_pit
    call interrupt_enable

    pop rbp
    ret

interrupt_enable:
    sti
    ret

interrupt_disable:
    cli
    ret

interrupt_get_ticks:
    mov rax, [pit_ticks]
    ret

setup_idt:
    push rbp
    mov rbp, rsp
    push rbx
    push r12

    mov rdi, idt
    mov rcx, 256 * 16
    xor eax, eax
    cld
    rep stosb

    xor rbx, rbx
    mov r12, isr_stub_table
.setup_exceptions:
    mov rax, [r12 + rbx * 8]
    mov rdx, 0x8E00
    call set_idt_entry
    inc rbx
    cmp rbx, 32
    jl .setup_exceptions

    xor r12, r12
.setup_irqs:
    lea rbx, [r12 + 32]
    mov rax, [irq_stub_table + r12 * 8]
    mov rdx, 0x8E00
    call set_idt_entry
    inc r12
    cmp r12, 16
    jl .setup_irqs

    mov rbx, 0x80
    mov rax, syscall_handler
    mov rdx, 0xEE00
    call set_idt_entry

    pop r12
    pop rbx
    pop rbp
    ret

set_idt_entry:
    push rbp
    mov rbp, rsp
    push rdi

    imul rdi, rbx, 16
    add rdi, idt

    mov word [rdi], ax
    shr rax, 16
    mov word [rdi + 6], ax
    shr rax, 16
    mov dword [rdi + 8], eax
    mov word [rdi + 2], 0x08
    mov word [rdi + 4], dx
    mov dword [rdi + 12], 0

    pop rdi
    pop rbp
    ret

init_pic:
    push rbp
    mov rbp, rsp

    mov al, 0x11
    out 0x20, al
    out 0xA0, al

    mov al, 32
    out 0x21, al
    mov al, 40
    out 0xA1, al

    mov al, 4
    out 0x21, al
    mov al, 2
    out 0xA1, al

    mov al, 0x01
    out 0x21, al
    out 0xA1, al

    mov al, 0xFC
    out 0x21, al
    mov al, 0xFF
    out 0xA1, al

    pop rbp
    ret

init_pit:
    push rbp
    mov rbp, rsp

    mov al, 0x36
    out 0x43, al
    mov ax, 11932
    out 0x40, al
    mov al, ah
    out 0x40, al

    pop rbp
    ret

isr_common_stub:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push rbp
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13
    push r14
    push r15

    mov r12, [rsp + 15 * 8]

    mov rdi, exception_msg
    call console_write_string

    mov rax, r12
    xor rdx, rdx
    mov rcx, 10
    div rcx
    test rax, rax
    jz .print_ones
    add al, '0'
    movzx rdi, al
    push rdx
    call console_write_char
    pop rdx
.print_ones:
    add dl, '0'
    movzx rdi, dl
    call console_write_char

    mov rdi, 10
    call console_write_char

    cmp r12, 3
    je .resume_trap

.fatal_halt:
    cli
    hlt
    jmp .fatal_halt

.resume_trap:
    pop r15
    pop r14
    pop r13
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rbp
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    add rsp, 16
    iretq

irq_common_stub:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push rbp
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13
    push r14
    push r15

    mov rbx, [rsp + 15 * 8]
    sub rbx, 32

    cmp rbx, 0
    je .timer_irq
    cmp rbx, 1
    je .keyboard_irq
    jmp .send_eoi

.timer_irq:
    inc qword [pit_ticks]
    jmp .send_eoi

.keyboard_irq:
    in al, 0x60
    movzx rdi, al
    call keyboard_irq_handler

.send_eoi:
    cmp rbx, 8
    jl .master_eoi
    mov al, 0x20
    out 0xA0, al
.master_eoi:
    mov al, 0x20
    out 0x20, al

    pop r15
    pop r14
    pop r13
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rbp
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    add rsp, 16
    iretq

keyboard_irq_handler:
    push rbp
    mov rbp, rsp

    cmp dil, 0x2A
    je .shift_down
    cmp dil, 0x36
    je .shift_down
    cmp dil, 0xAA
    je .shift_up
    cmp dil, 0xB6
    je .shift_up
    cmp dil, 0x3A
    je .caps_toggle

    cmp dil, 0x80
    jae .done

    movzx rax, dil
    cmp rax, 0x3A
    jae .done

    cmp byte [kb_shift], 0
    jne .use_shift_map
    mov al, [kb_map_normal + rax]
    jmp .apply_caps

.use_shift_map:
    mov al, [kb_map_shift + rax]

.apply_caps:
    test al, al
    jz .done
    cmp byte [kb_caps], 0
    je .push_char
    cmp al, 'a'
    jl .check_upper_caps
    cmp al, 'z'
    jg .push_char
    sub al, 32
    jmp .push_char

.check_upper_caps:
    cmp al, 'A'
    jl .push_char
    cmp al, 'Z'
    jg .push_char
    add al, 32

.push_char:
    mov rcx, [kb_head]
    mov rdx, rcx
    inc rdx
    and rdx, 0xFF
    cmp rdx, [kb_tail]
    je .done
    mov [kb_buffer + rcx], al
    mov [kb_head], rdx
    jmp .done

.shift_down:
    mov byte [kb_shift], 1
    jmp .done

.shift_up:
    mov byte [kb_shift], 0
    jmp .done

.caps_toggle:
    xor byte [kb_caps], 1

.done:
    pop rbp
    ret

keyboard_poll_char:
    mov rcx, [kb_tail]
    cmp rcx, [kb_head]
    je .empty
    movzx rax, byte [kb_buffer + rcx]
    inc rcx
    and rcx, 0xFF
    mov [kb_tail], rcx
    ret
.empty:
    xor rax, rax
    ret

syscall_handler:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push rbp
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13
    push r14
    push r15

    cmp rax, MAX_SYSCALL
    jae .invalid_syscall
    call [syscall_table + rax * 8]
    jmp .done

.invalid_syscall:
    mov rax, -1

.done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rbp
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    iretq

sys_exit:
sys_read:
sys_write:
sys_open:
sys_close:
sys_stat:
sys_exec:
sys_fork:
sys_getpid:
sys_sleep:
    xor rax, rax
    ret

section .rodata
isr_stub_table:
    dq isr_stub_0, isr_stub_1, isr_stub_2, isr_stub_3
    dq isr_stub_4, isr_stub_5, isr_stub_6, isr_stub_7
    dq isr_stub_8, isr_stub_9, isr_stub_10, isr_stub_11
    dq isr_stub_12, isr_stub_13, isr_stub_14, isr_stub_15
    dq isr_stub_16, isr_stub_17, isr_stub_18, isr_stub_19
    dq isr_stub_20, isr_stub_21, isr_stub_22, isr_stub_23
    dq isr_stub_24, isr_stub_25, isr_stub_26, isr_stub_27
    dq isr_stub_28, isr_stub_29, isr_stub_30, isr_stub_31

irq_stub_table:
    dq irq_stub_0, irq_stub_1, irq_stub_2, irq_stub_3
    dq irq_stub_4, irq_stub_5, irq_stub_6, irq_stub_7
    dq irq_stub_8, irq_stub_9, irq_stub_10, irq_stub_11
    dq irq_stub_12, irq_stub_13, irq_stub_14, irq_stub_15

exception_msg db 'CPU Exception: ', 0

kb_map_normal:
    db 0, 27, '1', '2', '3', '4', '5', '6', '7', '8', '9', '0', '-', '=', 8, 9
    db 'q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p', '[', ']', 13, 0
    db 'a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l', ';', 39, '`', 0, 92
    db 'z', 'x', 'c', 'v', 'b', 'n', 'm', ',', '.', '/', 0, '*', 0, ' '

kb_map_shift:
    db 0, 27, '!', '@', '#', '$', '%', '^', '&', '*', '(', ')', '_', '+', 8, 9
    db 'Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P', '{', '}', 13, 0
    db 'A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L', ':', '"', '~', 0, '|'
    db 'Z', 'X', 'C', 'V', 'B', 'N', 'M', '<', '>', '?', 0, '*', 0, ' '

MAX_SYSCALL equ 10
syscall_table:
    dq sys_exit
    dq sys_read
    dq sys_write
    dq sys_open
    dq sys_close
    dq sys_stat
    dq sys_exec
    dq sys_fork
    dq sys_getpid
    dq sys_sleep

section .data
idtr:
    dw 256 * 16 - 1
    dq idt

section .bss
align 16
idt resb 256 * 16
pit_ticks resq 1
kb_head resq 1
kb_tail resq 1
kb_buffer resb 256
kb_shift resb 1
kb_caps resb 1
