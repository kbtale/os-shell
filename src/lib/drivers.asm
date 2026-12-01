[BITS 64]
[GLOBAL drivers_init]
[GLOBAL driver_register]
[GLOBAL driver_unregister]
[GLOBAL driver_find]
[GLOBAL driver_open]
[GLOBAL driver_close]
[GLOBAL driver_read]
[GLOBAL driver_write]
[GLOBAL driver_ioctl]

extern memory_copy
extern utils_strcmp
extern console_write_string

MAX_DRIVERS         equ 16
DRIVER_ENTRY_SIZE   equ 32
DRIVER_NAME_OFFSET  equ 0
DRIVER_OPS_OFFSET   equ 8
DRIVER_OPEN_OFFSET  equ 0
DRIVER_CLOSE_OFFSET equ 8
DRIVER_READ_OFFSET  equ 16
DRIVER_WRITE_OFFSET equ 24
DRIVER_IOCTL_OFFSET equ 32

section .text

drivers_init:
    push rbp
    mov rbp, rsp

    mov qword [driver_count], 0
    call register_builtin_drivers

    pop rbp
    ret

driver_register:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13

    mov rbx, rdi
    mov r12, rsi

    mov rax, [driver_count]
    cmp rax, MAX_DRIVERS
    jge .error

    mov rdi, rbx
    call driver_find
    cmp rax, -1
    jne .error

    mov rax, [driver_count]
    imul r13, rax, DRIVER_ENTRY_SIZE
    add r13, driver_table

    imul rdx, rax, 64
    lea rdi, [driver_name_buffer + rdx]
    mov rsi, rbx
    push rdi
    call copy_string
    pop rdi

    mov [r13 + DRIVER_NAME_OFFSET], rdi
    mov [r13 + DRIVER_OPS_OFFSET], r12
    inc qword [driver_count]

    xor rax, rax
    jmp .done

.error:
    mov rax, -1

.done:
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

driver_unregister:
    push rbp
    mov rbp, rsp
    push rbx
    push r12

    call driver_find
    cmp rax, -1
    je .error

    mov rbx, rax
    imul r12, rbx, DRIVER_ENTRY_SIZE
    add r12, driver_table

    mov rax, [driver_count]
    dec rax
    cmp rbx, rax
    je .last

    imul rax, DRIVER_ENTRY_SIZE
    add rax, driver_table
    mov rdi, r12
    mov rsi, rax
    mov rdx, DRIVER_ENTRY_SIZE
    call memory_copy

.last:
    dec qword [driver_count]
    xor rax, rax
    jmp .done

.error:
    mov rax, -1

.done:
    pop r12
    pop rbx
    pop rbp
    ret

driver_find:
    push rbp
    mov rbp, rsp
    push rbx
    push r12

    mov rbx, rdi
    xor r12, r12

.loop:
    cmp r12, [driver_count]
    jge .not_found

    imul rax, r12, DRIVER_ENTRY_SIZE
    add rax, driver_table
    mov rdi, rbx
    mov rsi, [rax + DRIVER_NAME_OFFSET]
    call utils_strcmp
    test rax, rax
    jz .found

    inc r12
    jmp .loop

.found:
    mov rax, r12
    jmp .done

.not_found:
    mov rax, -1

.done:
    pop r12
    pop rbx
    pop rbp
    ret

driver_open:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13

    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx

    mov rdi, rbx
    call driver_find
    cmp rax, -1
    je .error

    imul rax, DRIVER_ENTRY_SIZE
    add rax, driver_table
    mov rax, [rax + DRIVER_OPS_OFFSET]
    cmp qword [rax + DRIVER_OPEN_OFFSET], 0
    je .error

    mov rdi, r12
    mov rsi, r13
    call [rax + DRIVER_OPEN_OFFSET]
    jmp .done

.error:
    mov rax, -1

.done:
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

driver_close:
    push rbp
    mov rbp, rsp
    push rbx

    mov rbx, rdi
    mov rax, rdi
    shr rax, 48
    cmp rax, [driver_count]
    jge .error

    imul rax, DRIVER_ENTRY_SIZE
    add rax, driver_table
    mov rax, [rax + DRIVER_OPS_OFFSET]
    cmp qword [rax + DRIVER_CLOSE_OFFSET], 0
    je .error

    mov rdi, rbx
    call [rax + DRIVER_CLOSE_OFFSET]
    jmp .done

.error:
    mov rax, -1

.done:
    pop rbx
    pop rbp
    ret

driver_read:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13

    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx

    mov rax, rdi
    shr rax, 48
    cmp rax, [driver_count]
    jge .error

    imul rax, DRIVER_ENTRY_SIZE
    add rax, driver_table
    mov rax, [rax + DRIVER_OPS_OFFSET]
    cmp qword [rax + DRIVER_READ_OFFSET], 0
    je .error

    mov rdi, rbx
    mov rsi, r12
    mov rdx, r13
    call [rax + DRIVER_READ_OFFSET]
    jmp .done

.error:
    mov rax, -1

.done:
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

driver_write:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13

    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx

    mov rax, rdi
    shr rax, 48
    cmp rax, [driver_count]
    jge .error

    imul rax, DRIVER_ENTRY_SIZE
    add rax, driver_table
    mov rax, [rax + DRIVER_OPS_OFFSET]
    cmp qword [rax + DRIVER_WRITE_OFFSET], 0
    je .error

    mov rdi, rbx
    mov rsi, r12
    mov rdx, r13
    call [rax + DRIVER_WRITE_OFFSET]
    jmp .done

.error:
    mov rax, -1

.done:
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

driver_ioctl:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13

    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx

    mov rax, rdi
    shr rax, 48
    cmp rax, [driver_count]
    jge .error

    imul rax, DRIVER_ENTRY_SIZE
    add rax, driver_table
    mov rax, [rax + DRIVER_OPS_OFFSET]
    cmp qword [rax + DRIVER_IOCTL_OFFSET], 0
    je .error

    mov rdi, rbx
    mov rsi, r12
    mov rdx, r13
    call [rax + DRIVER_IOCTL_OFFSET]
    jmp .done

.error:
    mov rax, -1

.done:
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

register_builtin_drivers:
    push rbp
    mov rbp, rsp

    mov rdi, console_driver_name
    mov rsi, console_driver_ops
    call driver_register

    mov rdi, keyboard_driver_name
    mov rsi, keyboard_driver_ops
    call driver_register

    mov rdi, serial_driver_name
    mov rsi, serial_driver_ops
    call driver_register

    pop rbp
    ret

copy_string:
    xor rcx, rcx
.loop:
    cmp rcx, 63
    jge .term
    mov al, [rsi + rcx]
    mov [rdi + rcx], al
    test al, al
    jz .done
    inc rcx
    jmp .loop
.term:
    mov byte [rdi + rcx], 0
.done:
    ret

console_open:
    mov rax, 1
    ret

console_close:
    xor rax, rax
    ret

console_read:
    xor rax, rax
    ret

console_write:
    push rdx
    mov rdi, rsi
    call console_write_string
    pop rax
    ret

keyboard_open:
    mov rax, (1 << 48) | 1
    ret

keyboard_close:
    xor rax, rax
    ret

keyboard_read:
    xor rax, rax
    ret

serial_open:
    mov rax, (2 << 48) | 1
    ret

serial_close:
    xor rax, rax
    ret

serial_read:
    xor rax, rax
    ret

serial_write:
    mov rax, rdx
    ret

section .rodata
console_driver_name  db 'console', 0
keyboard_driver_name db 'keyboard', 0
serial_driver_name   db 'serial', 0

console_driver_ops:
    dq console_open, console_close, console_read, console_write, 0

keyboard_driver_ops:
    dq keyboard_open, keyboard_close, keyboard_read, 0, 0

serial_driver_ops:
    dq serial_open, serial_close, serial_read, serial_write, 0

section .data
driver_count dq 0

section .bss
driver_table       resb MAX_DRIVERS * DRIVER_ENTRY_SIZE
driver_name_buffer resb 64 * MAX_DRIVERS
