[BITS 64]
[GLOBAL memory_init]
[GLOBAL memory_alloc]
[GLOBAL memory_free]
[GLOBAL memory_copy]
[GLOBAL memory_set]
[GLOBAL memory_get_stats]

HEAP_START      equ 0x1000000
HEAP_END        equ 0x2000000
HEAP_TOTAL_SIZE equ HEAP_END - HEAP_START
MAX_FREE_BLOCKS equ 1024
MAGIC_ALLOC     equ 0x1234567890ABCDEF

section .text

memory_init:
    push rbp
    mov rbp, rsp

    mov qword [heap_start], HEAP_START
    mov qword [heap_end], HEAP_END
    mov qword [allocated_bytes], 0
    mov qword [free_list_count], 1

    mov rdi, free_list
    mov qword [rdi], HEAP_START
    mov qword [rdi + 8], HEAP_TOTAL_SIZE
    mov qword [rdi + 16], 0
    mov qword [free_list_head], rdi

    pop rbp
    ret

memory_alloc:
    push rbp
    mov rbp, rsp
    push rbx
    push rcx
    push rdx
    push rsi

    test rdi, rdi
    jz .no_memory

    add rdi, 15
    and rdi, ~15
    add rdi, 16

    mov rsi, [free_list_head]
    xor rdx, rdx

.find_block:
    test rsi, rsi
    jz .no_memory

    cmp qword [rsi + 8], rdi
    jge .block_found

    mov rdx, rsi
    mov rsi, [rsi + 16]
    jmp .find_block

.block_found:
    mov rax, [rsi + 8]
    sub rax, rdi
    cmp rax, 32
    jl .allocate_block

    mov rcx, [free_list_count]
    cmp rcx, MAX_FREE_BLOCKS
    jae .allocate_block

    mov rbx, [rsi]
    add rbx, rdi
    mov qword [rsi + 8], rdi

    imul rcx, 24
    add rcx, free_list

    mov qword [rcx], rbx
    mov qword [rcx + 8], rax
    mov r8, [rsi + 16]
    mov qword [rcx + 16], r8
    mov qword [rsi + 16], rcx
    inc qword [free_list_count]

.allocate_block:
    mov rax, [rsi]
    mov rbx, [rsi + 16]

    test rdx, rdx
    jz .remove_head
    mov qword [rdx + 16], rbx
    jmp .setup_header

.remove_head:
    mov qword [free_list_head], rbx

.setup_header:
    mov rbx, [rsi + 8]
    mov qword [rax], rbx
    mov r8, MAGIC_ALLOC
    mov qword [rax + 8], r8
    add [allocated_bytes], rbx
    add rax, 16
    jmp .done

.no_memory:
    xor rax, rax

.done:
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rbp
    ret

memory_free:
    push rbp
    mov rbp, rsp
    push rax
    push rbx
    push rcx
    push rdx

    test rdi, rdi
    jz .done

    sub rdi, 16
    mov rax, MAGIC_ALLOC
    cmp qword [rdi + 8], rax
    jne .done

    mov qword [rdi + 8], 0
    mov rbx, [rdi]
    sub [allocated_bytes], rbx

    mov rcx, [free_list_count]
    cmp rcx, MAX_FREE_BLOCKS
    jae .done

    imul rcx, 24
    add rcx, free_list

    mov qword [rcx], rdi
    mov qword [rcx + 8], rbx
    mov rdx, [free_list_head]
    mov qword [rcx + 16], rdx
    mov qword [free_list_head], rcx
    inc qword [free_list_count]

.done:
    pop rdx
    pop rcx
    pop rbx
    pop rax
    pop rbp
    ret

memory_copy:
    push rbp
    mov rbp, rsp
    push rax
    push rcx
    push rsi
    push rdi

    test rdx, rdx
    jz .done

    mov rax, rdi
    sub rax, rsi
    cmp rax, rdx
    jb .backward_copy

    cld
    mov rcx, rdx
    shr rcx, 3
    rep movsq
    mov rcx, rdx
    and rcx, 7
    rep movsb
    jmp .done

.backward_copy:
    add rdi, rdx
    dec rdi
    add rsi, rdx
    dec rsi
    std
    mov rcx, rdx
    rep movsb
    cld

.done:
    pop rdi
    pop rsi
    pop rcx
    pop rax
    pop rbp
    ret

memory_set:
    push rbp
    mov rbp, rsp
    push rax
    push rcx
    push rdi

    test rdx, rdx
    jz .done

    movzx rax, sil
    mov r8, 0x0101010101010101
    imul rax, r8

    cld
    mov rcx, rdx
    shr rcx, 3
    rep stosq
    mov rcx, rdx
    and rcx, 7
    rep stosb

.done:
    pop rdi
    pop rcx
    pop rax
    pop rbp
    ret

memory_get_stats:
    mov rax, HEAP_TOTAL_SIZE
    mov rdx, [allocated_bytes]
    mov rcx, rax
    sub rcx, rdx
    ret

section .data
heap_start      dq HEAP_START
heap_end        dq HEAP_END
allocated_bytes dq 0
free_list_head  dq 0
free_list_count dq 0

section .bss
free_list resb 24 * MAX_FREE_BLOCKS
