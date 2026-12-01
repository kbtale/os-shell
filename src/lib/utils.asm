[BITS 64]
[GLOBAL utils_init]
[GLOBAL utils_strcmp]
[GLOBAL utils_strncmp]
[GLOBAL utils_strlen]
[GLOBAL utils_strcpy]
[GLOBAL utils_strncpy]
[GLOBAL utils_strcat]
[GLOBAL utils_strncat]
[GLOBAL utils_atoi]
[GLOBAL utils_itoa]
[GLOBAL utils_htoa]
[GLOBAL utils_toupper]
[GLOBAL utils_tolower]
[GLOBAL utils_isalpha]
[GLOBAL utils_isdigit]
[GLOBAL utils_isalnum]
[GLOBAL utils_isspace]
[GLOBAL utils_split]
[GLOBAL utils_trim]

section .text

utils_init:
    ret

utils_strcmp:
.loop:
    movzx rax, byte [rdi]
    movzx rcx, byte [rsi]
    cmp rax, rcx
    jne .not_equal
    test rax, rax
    jz .equal
    inc rdi
    inc rsi
    jmp .loop
.not_equal:
    sub rax, rcx
    ret
.equal:
    xor rax, rax
    ret

utils_strncmp:
    test rdx, rdx
    jz .equal
.loop:
    movzx rax, byte [rdi]
    movzx rcx, byte [rsi]
    cmp rax, rcx
    jne .not_equal
    test rax, rax
    jz .equal
    inc rdi
    inc rsi
    dec rdx
    jnz .loop
.equal:
    xor rax, rax
    ret
.not_equal:
    sub rax, rcx
    ret

utils_strlen:
    mov rax, rdi
.loop:
    cmp byte [rdi], 0
    je .done
    inc rdi
    jmp .loop
.done:
    sub rdi, rax
    mov rax, rdi
    ret

utils_strcpy:
    mov rax, rdi
.loop:
    mov cl, [rsi]
    mov [rdi], cl
    test cl, cl
    jz .done
    inc rsi
    inc rdi
    jmp .loop
.done:
    ret

utils_strncpy:
    mov rax, rdi
    test rdx, rdx
    jz .done
.loop:
    mov cl, [rsi]
    mov [rdi], cl
    test cl, cl
    jz .pad
    inc rsi
    inc rdi
    dec rdx
    jnz .loop
    ret
.pad:
    inc rdi
    dec rdx
    jz .done
    mov byte [rdi], 0
    jmp .pad
.done:
    ret

utils_strcat:
    push rbx
    mov rbx, rdi
    call utils_strlen
    add rdi, rax
    call utils_strcpy
    mov rax, rbx
    pop rbx
    ret

utils_strncat:
    push rbx
    push r12
    mov rbx, rdi
    mov r12, rdx
    call utils_strlen
    add rdi, rax
    mov rdx, r12
    call utils_strncpy
    mov rax, rbx
    pop r12
    pop rbx
    ret

utils_atoi:
    xor rax, rax
    xor r8, r8
    cmp byte [rdi], '-'
    jne .check_plus
    mov r8, 1
    inc rdi
    jmp .convert
.check_plus:
    cmp byte [rdi], '+'
    jne .convert
    inc rdi
.convert:
    movzx rcx, byte [rdi]
    test cl, cl
    jz .finish
    sub rcx, '0'
    cmp rcx, 10
    jae .finish
    imul rax, 10
    add rax, rcx
    inc rdi
    jmp .convert
.finish:
    test r8, r8
    jz .done
    neg rax
.done:
    ret

utils_itoa:
    push rbx
    push r12
    push r13
    push r14

    mov r14, rdi
    mov rbx, rdi
    mov r12, rsi

    test r12, r12
    jns .positive
    mov byte [rbx], '-'
    inc rbx
    neg r12

.positive:
    mov rdi, rbx
    mov rax, r12
    mov r13, 10

    test rax, rax
    jnz .convert
    mov byte [rdi], '0'
    inc rdi
    mov byte [rdi], 0
    jmp .done

.convert:
    test rax, rax
    jz .reverse
    xor rdx, rdx
    div r13
    add dl, '0'
    mov [rdi], dl
    inc rdi
    jmp .convert

.reverse:
    mov byte [rdi], 0
    lea rsi, [rdi - 1]
    mov rdi, rbx

.reverse_loop:
    cmp rdi, rsi
    jae .done
    mov al, [rdi]
    mov ah, [rsi]
    mov [rdi], ah
    mov [rsi], al
    inc rdi
    dec rsi
    jmp .reverse_loop

.done:
    mov rax, r14
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

utils_htoa:
    push rbx
    push r12
    push r13
    push r14
    push r15

    mov r15, rdi
    mov rbx, rdi
    mov r12, rsi

    mov byte [rbx], '0'
    mov byte [rbx + 1], 'x'
    add rbx, 2

    mov rdi, rbx
    mov rax, r12
    mov r13, 16
    mov r14, hex_digits

    test rax, rax
    jnz .convert
    mov byte [rdi], '0'
    inc rdi
    mov byte [rdi], 0
    jmp .done

.convert:
    test rax, rax
    jz .reverse
    xor rdx, rdx
    div r13
    movzx rdx, dl
    mov dl, [r14 + rdx]
    mov [rdi], dl
    inc rdi
    jmp .convert

.reverse:
    mov byte [rdi], 0
    lea rsi, [rdi - 1]
    mov rdi, rbx

.reverse_loop:
    cmp rdi, rsi
    jae .done
    mov al, [rdi]
    mov ah, [rsi]
    mov [rdi], ah
    mov [rsi], al
    inc rdi
    dec rsi
    jmp .reverse_loop

.done:
    mov rax, r15
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

utils_toupper:
    mov rax, rdi
    cmp rax, 'a'
    jl .done
    cmp rax, 'z'
    jg .done
    sub rax, 32
.done:
    ret

utils_tolower:
    mov rax, rdi
    cmp rax, 'A'
    jl .done
    cmp rax, 'Z'
    jg .done
    add rax, 32
.done:
    ret

utils_isalpha:
    cmp rdi, 'A'
    jl .no
    cmp rdi, 'Z'
    jle .yes
    cmp rdi, 'a'
    jl .no
    cmp rdi, 'z'
    jle .yes
.no:
    xor rax, rax
    ret
.yes:
    mov rax, 1
    ret

utils_isdigit:
    cmp rdi, '0'
    jl .no
    cmp rdi, '9'
    jle .yes
.no:
    xor rax, rax
    ret
.yes:
    mov rax, 1
    ret

utils_isalnum:
    call utils_isalpha
    test rax, rax
    jnz .done
    call utils_isdigit
.done:
    ret

utils_isspace:
    cmp rdi, ' '
    je .yes
    cmp rdi, 9
    je .yes
    cmp rdi, 10
    je .yes
    cmp rdi, 11
    je .yes
    cmp rdi, 12
    je .yes
    cmp rdi, 13
    je .yes
    xor rax, rax
    ret
.yes:
    mov rax, 1
    ret

utils_strchr:
.loop:
    movzx rax, byte [rdi]
    cmp rax, rsi
    je .found
    test rax, rax
    jz .not_found
    inc rdi
    jmp .loop
.found:
    mov rax, rdi
    ret
.not_found:
    xor rax, rax
    ret

utils_split:
    push rbx
    push r12
    push r13
    push r14
    push r15

    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx
    mov r14, rcx
    xor r15, r15

    cmp byte [rbx], 0
    je .done
    test r14, r14
    jle .done

    mov [r13], rbx
    inc r15

.find_loop:
    cmp r15, r14
    jge .done
    mov rdi, rbx
    mov rsi, r12
    call utils_strchr
    test rax, rax
    jz .done
    mov byte [rax], 0
    lea rbx, [rax + 1]
    cmp byte [rbx], 0
    je .done
    mov [r13 + r15 * 8], rbx
    inc r15
    jmp .find_loop

.done:
    mov rax, r15
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

utils_trim:
    push rbx
    push r12

    mov rbx, rdi
.trim_left:
    movzx rdi, byte [rbx]
    test rdi, rdi
    jz .left_done
    call utils_isspace
    test rax, rax
    jz .left_done
    inc rbx
    jmp .trim_left

.left_done:
    mov r12, rbx
    mov rdi, r12
    call utils_strlen
    test rax, rax
    jz .done
    lea rbx, [r12 + rax - 1]

.trim_right:
    cmp rbx, r12
    jl .done
    movzx rdi, byte [rbx]
    call utils_isspace
    test rax, rax
    jz .done
    mov byte [rbx], 0
    dec rbx
    jmp .trim_right

.done:
    mov rax, r12
    pop r12
    pop rbx
    ret

section .rodata
hex_digits db "0123456789ABCDEF"
