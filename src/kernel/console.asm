[BITS 64]
[GLOBAL console_init]
[GLOBAL console_clear]
[GLOBAL console_write_char]
[GLOBAL console_write_string]
[GLOBAL console_write_line]
[GLOBAL console_read_char]
[GLOBAL console_read_line]
[GLOBAL console_set_cursor]
[GLOBAL console_get_cursor]

extern keyboard_poll_char

VIDEO_MEMORY   equ 0xB8000
SCREEN_WIDTH   equ 80
SCREEN_HEIGHT  equ 25
DEFAULT_ATTRIB equ 0x0F
COM1_PORT      equ 0x3F8

section .text

serial_init:
    push rax
    push rdx

    mov dx, COM1_PORT + 1
    xor al, al
    out dx, al

    mov dx, COM1_PORT + 3
    mov al, 0x80
    out dx, al

    mov dx, COM1_PORT
    mov al, 0x03
    out dx, al

    mov dx, COM1_PORT + 1
    xor al, al
    out dx, al

    mov dx, COM1_PORT + 3
    mov al, 0x03
    out dx, al

    mov dx, COM1_PORT + 2
    mov al, 0xC7
    out dx, al

    mov dx, COM1_PORT + 4
    mov al, 0x0B
    out dx, al

    pop rdx
    pop rax
    ret

serial_write_byte:
    push rax
    push rcx
    push rdx

    mov cl, dil
    mov dx, COM1_PORT + 5
.wait_tx:
    in al, dx
    test al, 0x20
    jz .wait_tx

    mov dx, COM1_PORT
    mov al, cl
    out dx, al

    pop rdx
    pop rcx
    pop rax
    ret

serial_poll_char:
    push rdx
    mov dx, COM1_PORT + 5
    in al, dx
    test al, 0x01
    jz .none
    mov dx, COM1_PORT
    in al, dx
    movzx rax, al
    pop rdx
    ret
.none:
    xor rax, rax
    pop rdx
    ret

console_init:
    push rbp
    mov rbp, rsp

    call serial_init
    mov byte [console_color], DEFAULT_ATTRIB
    call console_clear

    pop rbp
    ret

console_clear:
    push rbp
    mov rbp, rsp
    push rax
    push rcx
    push rdi
    push rsi

    mov rdi, VIDEO_MEMORY
    mov rcx, SCREEN_WIDTH * SCREEN_HEIGHT
    mov ax, 0x0F20
    cld
    rep stosw

    mov qword [console_row], 0
    mov qword [console_col], 0

    xor rdi, rdi
    xor rsi, rsi
    call console_set_cursor

    pop rsi
    pop rdi
    pop rcx
    pop rax
    pop rbp
    ret

console_write_char:
    push rbp
    mov rbp, rsp
    push rax
    push rbx
    push rdx
    push rdi
    push rsi

    cmp dil, 10
    je .newline
    cmp dil, 13
    je .carriage_return
    cmp dil, 8
    je .backspace
    cmp dil, 9
    je .tab

    call serial_write_byte

    mov rax, [console_row]
    mov rdx, SCREEN_WIDTH
    mul rdx
    add rax, [console_col]
    shl rax, 1
    add rax, VIDEO_MEMORY

    mov bl, [console_color]
    mov byte [rax], dil
    mov byte [rax + 1], bl

    inc qword [console_col]
    cmp qword [console_col], SCREEN_WIDTH
    jl .done

    mov qword [console_col], 0
    inc qword [console_row]
    call .check_scroll
    jmp .done

.newline:
    mov rdi, 13
    call serial_write_byte
    mov rdi, 10
    call serial_write_byte
    mov qword [console_col], 0
    inc qword [console_row]
    call .check_scroll
    jmp .done

.carriage_return:
    mov rdi, 13
    call serial_write_byte
    mov qword [console_col], 0
    jmp .done

.backspace:
    mov rdi, 8
    call serial_write_byte
    mov rdi, ' '
    call serial_write_byte
    mov rdi, 8
    call serial_write_byte

    cmp qword [console_col], 0
    je .done
    dec qword [console_col]

    mov rax, [console_row]
    mov rdx, SCREEN_WIDTH
    mul rdx
    add rax, [console_col]
    shl rax, 1
    add rax, VIDEO_MEMORY

    mov byte [rax], ' '
    mov bl, [console_color]
    mov byte [rax + 1], bl
    jmp .done

.tab:
    mov rdi, ' '
    call serial_write_byte
    mov rax, [console_col]
    add rax, 8
    and rax, ~7
    mov [console_col], rax
    cmp qword [console_col], SCREEN_WIDTH
    jl .done
    mov qword [console_col], 0
    inc qword [console_row]
    call .check_scroll
    jmp .done

.check_scroll:
    cmp qword [console_row], SCREEN_HEIGHT
    jl .no_scroll

    push rdi
    push rsi
    push rcx

    mov rdi, VIDEO_MEMORY
    mov rsi, VIDEO_MEMORY + (SCREEN_WIDTH * 2)
    mov rcx, (SCREEN_HEIGHT - 1) * SCREEN_WIDTH
    cld
    rep movsw

    mov rcx, SCREEN_WIDTH
    mov ax, 0x0F20
    rep stosw

    dec qword [console_row]

    pop rcx
    pop rsi
    pop rdi

.no_scroll:
    ret

.done:
    mov rdi, [console_col]
    mov rsi, [console_row]
    call console_set_cursor

    pop rsi
    pop rdi
    pop rdx
    pop rbx
    pop rax
    pop rbp
    ret

console_write_string:
    push rbp
    mov rbp, rsp
    push rsi
    push rax
    push rdi

    mov rsi, rdi
.loop:
    lodsb
    test al, al
    jz .done
    movzx rdi, al
    call console_write_char
    jmp .loop

.done:
    pop rdi
    pop rax
    pop rsi
    pop rbp
    ret

console_write_line:
    push rbp
    mov rbp, rsp

    call console_write_string
    mov rdi, 10
    call console_write_char

    pop rbp
    ret

console_read_char:
    push rbp
    mov rbp, rsp

.wait_input:
    call keyboard_poll_char
    test rax, rax
    jnz .got_char

    call serial_poll_char
    test rax, rax
    jnz .normalize_serial

    hlt
    jmp .wait_input

.normalize_serial:
    cmp al, 127
    je .to_backspace
    cmp al, 10
    je .to_enter
    jmp .got_char

.to_backspace:
    mov rax, 8
    jmp .got_char

.to_enter:
    mov rax, 13

.got_char:
    pop rbp
    ret

console_read_line:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13

    mov rbx, rdi
    xor r12, r12
    mov r13, rsi
    test r13, r13
    jz .done_empty
    dec r13

.read_loop:
    call console_read_char

    cmp al, 13
    je .done
    cmp al, 8
    je .backspace
    cmp al, 32
    jl .read_loop
    cmp al, 126
    jg .read_loop

    cmp r12, r13
    jge .read_loop

    mov [rbx + r12], al
    inc r12

    movzx rdi, al
    call console_write_char
    jmp .read_loop

.backspace:
    test r12, r12
    jz .read_loop
    dec r12
    mov rdi, 8
    call console_write_char
    jmp .read_loop

.done:
    mov byte [rbx + r12], 0
    mov rdi, 10
    call console_write_char
    mov rax, r12
    jmp .exit

.done_empty:
    xor rax, rax

.exit:
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

console_set_cursor:
    push rbp
    mov rbp, rsp
    push rax
    push rbx
    push rdx

    mov rax, rsi
    mov rdx, SCREEN_WIDTH
    mul rdx
    add rax, rdi
    mov rbx, rax

    mov dx, 0x3D4
    mov al, 0x0F
    out dx, al

    mov dx, 0x3D5
    mov al, bl
    out dx, al

    mov dx, 0x3D4
    mov al, 0x0E
    out dx, al

    mov dx, 0x3D5
    mov al, bh
    out dx, al

    pop rdx
    pop rbx
    pop rax
    pop rbp
    ret

console_get_cursor:
    push rbp
    mov rbp, rsp
    push rbx

    mov dx, 0x3D4
    mov al, 0x0F
    out dx, al

    mov dx, 0x3D5
    in al, dx
    mov bl, al

    mov dx, 0x3D4
    mov al, 0x0E
    out dx, al

    mov dx, 0x3D5
    in al, dx
    mov bh, al

    movzx rax, bx
    xor rdx, rdx
    mov rbx, SCREEN_WIDTH
    div rbx

    pop rbx
    pop rbp
    ret

section .data
console_row   dq 0
console_col   dq 0
console_color db DEFAULT_ATTRIB
