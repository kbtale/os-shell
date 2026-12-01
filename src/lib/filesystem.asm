[BITS 64]
[GLOBAL fs_init]
[GLOBAL fs_open]
[GLOBAL fs_close]
[GLOBAL fs_read]
[GLOBAL fs_write]
[GLOBAL fs_seek]
[GLOBAL fs_tell]
[GLOBAL fs_stat]
[GLOBAL fs_mkdir]
[GLOBAL fs_rmdir]
[GLOBAL fs_unlink]
[GLOBAL fs_readdir]
[GLOBAL fs_list_current_dir]
[GLOBAL fs_remove]

extern memory_alloc
extern memory_free
extern memory_copy
extern memory_set
extern utils_strcmp
extern utils_strlen

MAX_OPEN_FILES   equ 16
FILE_TYPE        equ 1
DIR_TYPE         equ 2

SEEK_SET         equ 0
SEEK_CUR         equ 1
SEEK_END         equ 2

O_RDONLY         equ 0
O_WRONLY         equ 1
O_RDWR           equ 2
O_CREAT          equ 4
O_EXCL           equ 8
O_TRUNC          equ 16

NODE_PARENT      equ 0
NODE_CHILDREN    equ 8
NODE_NEXT        equ 16
NODE_TYPE        equ 24
NODE_SIZE        equ 32
NODE_CAPACITY    equ 40
NODE_DATA        equ 48
NODE_NAME        equ 56
NODE_NAME_MAX    equ 63
NODE_STRUCT_SIZE equ 128

section .text

fs_init:
    push rbp
    mov rbp, rsp
    push rbx

    mov rdi, root_dir
    xor rsi, rsi
    mov rdx, NODE_STRUCT_SIZE
    call memory_set

    mov qword [root_dir + NODE_TYPE], DIR_TYPE
    mov byte [root_dir + NODE_NAME], '/'
    mov byte [root_dir + NODE_NAME + 1], 0
    mov qword [current_dir], root_dir

    xor rcx, rcx
.clear_fds:
    mov qword [fd_table + rcx * 8], 0
    mov qword [fd_pos_table + rcx * 8], 0
    inc rcx
    cmp rcx, MAX_OPEN_FILES
    jl .clear_fds

    mov rdi, readme_name
    mov rsi, O_CREAT | O_WRONLY | O_TRUNC
    call fs_open
    cmp rax, 0
    jl .done
    mov rbx, rax

    mov rdi, readme_content
    call utils_strlen
    mov rdx, rax
    mov rdi, rbx
    mov rsi, readme_content
    call fs_write

    mov rdi, rbx
    call fs_close

.done:
    pop rbx
    pop rbp
    ret

fs_open:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14

    mov rbx, rdi
    mov r12, rsi

    mov rdi, rbx
    call find_file
    test rax, rax
    jz .not_found

    test r12, O_CREAT
    jz .open_existing
    test r12, O_EXCL
    jnz .error

.open_existing:
    mov r13, rax
    test r12, O_TRUNC
    jz .alloc_fd
    cmp qword [r13 + NODE_TYPE], FILE_TYPE
    jne .alloc_fd
    mov qword [r13 + NODE_SIZE], 0
    jmp .alloc_fd

.not_found:
    test r12, O_CREAT
    jz .error
    mov rdi, rbx
    mov rsi, FILE_TYPE
    call create_node
    test rax, rax
    jz .error
    mov r13, rax

.alloc_fd:
    call allocate_fd
    cmp rax, -1
    je .error
    mov r14, rax
    mov [fd_table + r14 * 8], r13
    mov qword [fd_pos_table + r14 * 8], 0
    mov rax, r14
    jmp .done

.error:
    mov rax, -1

.done:
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

fs_close:
    cmp rdi, 0
    jl .invalid
    cmp rdi, MAX_OPEN_FILES
    jge .invalid
    cmp qword [fd_table + rdi * 8], 0
    je .invalid
    mov qword [fd_table + rdi * 8], 0
    mov qword [fd_pos_table + rdi * 8], 0
    xor rax, rax
    ret
.invalid:
    mov rax, -1
    ret

fs_read:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15

    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx

    cmp rbx, 0
    jl .invalid
    cmp rbx, MAX_OPEN_FILES
    jge .invalid

    mov r14, [fd_table + rbx * 8]
    test r14, r14
    jz .invalid
    cmp qword [r14 + NODE_TYPE], FILE_TYPE
    jne .invalid

    mov r15, [fd_pos_table + rbx * 8]
    mov rax, [r14 + NODE_SIZE]
    cmp r15, rax
    jge .eof

    sub rax, r15
    cmp rax, r13
    jle .copy_data
    mov rax, r13

.copy_data:
    mov r13, rax
    mov rsi, [r14 + NODE_DATA]
    test rsi, rsi
    jz .eof
    add rsi, r15
    mov rdi, r12
    mov rdx, r13
    call memory_copy

    add r15, r13
    mov [fd_pos_table + rbx * 8], r15
    mov rax, r13
    jmp .done

.eof:
    xor rax, rax
    jmp .done

.invalid:
    mov rax, -1

.done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

fs_write:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15

    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx

    cmp rbx, 0
    jl .invalid
    cmp rbx, MAX_OPEN_FILES
    jge .invalid

    mov r14, [fd_table + rbx * 8]
    test r14, r14
    jz .invalid
    cmp qword [r14 + NODE_TYPE], FILE_TYPE
    jne .invalid

    mov r15, [fd_pos_table + rbx * 8]
    mov rax, r15
    add rax, r13

    cmp rax, [r14 + NODE_CAPACITY]
    jle .have_space

    push rax
    add rax, 256
    mov rdi, rax
    push rax
    call memory_alloc
    pop rcx
    test rax, rax
    jz .alloc_fail

    mov r8, rax
    mov rsi, [r14 + NODE_DATA]
    test rsi, rsi
    jz .swap_buf
    mov rdi, r8
    mov rdx, [r14 + NODE_SIZE]
    push r8
    push rcx
    call memory_copy
    mov rdi, [r14 + NODE_DATA]
    call memory_free
    pop rcx
    pop r8

.swap_buf:
    mov [r14 + NODE_DATA], r8
    mov [r14 + NODE_CAPACITY], rcx
    pop rax

.have_space:
    mov rdi, [r14 + NODE_DATA]
    add rdi, r15
    mov rsi, r12
    mov rdx, r13
    call memory_copy

    add r15, r13
    mov [fd_pos_table + rbx * 8], r15
    cmp r15, [r14 + NODE_SIZE]
    jle .return_count
    mov [r14 + NODE_SIZE], r15

.return_count:
    mov rax, r13
    jmp .done

.alloc_fail:
    pop rax
.invalid:
    mov rax, -1

.done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

fs_seek:
    cmp rdi, 0
    jl .error
    cmp rdi, MAX_OPEN_FILES
    jge .error
    mov r8, [fd_table + rdi * 8]
    test r8, r8
    jz .error

    cmp rdx, SEEK_SET
    je .set
    cmp rdx, SEEK_CUR
    je .cur
    cmp rdx, SEEK_END
    je .end
    jmp .error

.set:
    mov rax, rsi
    jmp .check
.cur:
    mov rax, [fd_pos_table + rdi * 8]
    add rax, rsi
    jmp .check
.end:
    mov rax, [r8 + NODE_SIZE]
    add rax, rsi
.check:
    cmp rax, 0
    jl .error
    mov [fd_pos_table + rdi * 8], rax
    ret
.error:
    mov rax, -1
    ret

fs_tell:
    cmp rdi, 0
    jl .error
    cmp rdi, MAX_OPEN_FILES
    jge .error
    cmp qword [fd_table + rdi * 8], 0
    je .error
    mov rax, [fd_pos_table + rdi * 8]
    ret
.error:
    mov rax, -1
    ret

fs_stat:
    push rbp
    mov rbp, rsp
    push rbx
    mov rbx, rsi
    call find_file
    test rax, rax
    jz .not_found
    mov [rbx], rax
    mov rdx, [rax + NODE_TYPE]
    mov [rbx + 8], rdx
    mov rdx, [rax + NODE_SIZE]
    mov [rbx + 16], rdx
    xor rax, rax
    jmp .done
.not_found:
    mov rax, -1
.done:
    pop rbx
    pop rbp
    ret

fs_mkdir:
    push rbp
    mov rbp, rsp
    push rbx
    mov rbx, rdi
    call find_file
    test rax, rax
    jnz .error
    mov rdi, rbx
    mov rsi, DIR_TYPE
    call create_node
    test rax, rax
    jz .error
    xor rax, rax
    jmp .done
.error:
    mov rax, -1
.done:
    pop rbx
    pop rbp
    ret

fs_rmdir:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    mov rbx, rdi
    call find_file
    test rax, rax
    jz .error
    cmp qword [rax + NODE_TYPE], DIR_TYPE
    jne .error
    cmp qword [rax + NODE_CHILDREN], 0
    jne .error
    mov r12, rax
    mov rdi, r12
    call unlink_node
    mov rdi, r12
    call memory_free
    xor rax, rax
    jmp .done
.error:
    mov rax, -1
.done:
    pop r12
    pop rbx
    pop rbp
    ret

fs_unlink:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    mov rbx, rdi
    call find_file
    test rax, rax
    jz .error
    cmp qword [rax + NODE_TYPE], FILE_TYPE
    jne .error
    mov r12, rax
    mov rdi, r12
    call unlink_node
    mov rdi, [r12 + NODE_DATA]
    test rdi, rdi
    jz .free_node
    call memory_free
.free_node:
    mov rdi, r12
    call memory_free
    xor rax, rax
    jmp .done
.error:
    mov rax, -1
.done:
    pop r12
    pop rbx
    pop rbp
    ret

fs_remove:
    push rbp
    mov rbp, rsp
    push rbx
    mov rbx, rdi
    call find_file
    test rax, rax
    jz .error
    cmp qword [rax + NODE_TYPE], DIR_TYPE
    je .is_dir
    mov rdi, rbx
    call fs_unlink
    jmp .done
.is_dir:
    mov rdi, rbx
    call fs_rmdir
    jmp .done
.error:
    mov rax, -1
.done:
    pop rbx
    pop rbp
    ret

fs_readdir:
    push rbp
    mov rbp, rsp
    mov rdi, rsi
    mov rsi, rdx
    call fs_list_current_dir
    pop rbp
    ret

fs_list_current_dir:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15

    mov rbx, rdi
    mov r12, rsi
    xor r13, r13
    xor r14, r14

    test r12, r12
    jz .done
    dec r12

    mov rax, [current_dir]
    mov r15, [rax + NODE_CHILDREN]

.entry_loop:
    test r15, r15
    jz .terminate

    lea rsi, [r15 + NODE_NAME]
.copy_name:
    mov al, [rsi]
    test al, al
    jz .after_name
    cmp r13, r12
    jge .terminate
    mov [rbx + r13], al
    inc r13
    inc rsi
    jmp .copy_name

.after_name:
    cmp qword [r15 + NODE_TYPE], DIR_TYPE
    jne .add_newline
    cmp r13, r12
    jge .terminate
    mov byte [rbx + r13], '/'
    inc r13

.add_newline:
    cmp r13, r12
    jge .terminate
    mov byte [rbx + r13], 10
    inc r13
    inc r14
    mov r15, [r15 + NODE_NEXT]
    jmp .entry_loop

.terminate:
    mov byte [rbx + r13], 0

.done:
    mov rax, r14
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

find_file:
    push rbp
    mov rbp, rsp
    push rbx
    push r12

    mov rbx, rdi
    mov rax, [current_dir]
    mov r12, [rax + NODE_CHILDREN]

.loop:
    test r12, r12
    jz .not_found
    lea rdi, [r12 + NODE_NAME]
    mov rsi, rbx
    call utils_strcmp
    test rax, rax
    jz .found
    mov r12, [r12 + NODE_NEXT]
    jmp .loop

.found:
    mov rax, r12
    jmp .done
.not_found:
    xor rax, rax
.done:
    pop r12
    pop rbx
    pop rbp
    ret

create_node:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13

    mov rbx, rdi
    mov r12, rsi

    mov rdi, NODE_STRUCT_SIZE
    call memory_alloc
    test rax, rax
    jz .error
    mov r13, rax

    mov rdi, r13
    xor rsi, rsi
    mov rdx, NODE_STRUCT_SIZE
    call memory_set

    mov [r13 + NODE_TYPE], r12
    mov rax, [current_dir]
    mov [r13 + NODE_PARENT], rax

    lea rdi, [r13 + NODE_NAME]
    mov rsi, rbx
    xor rcx, rcx
.copy_name:
    cmp rcx, NODE_NAME_MAX
    jge .name_done
    mov al, [rsi + rcx]
    mov [rdi + rcx], al
    test al, al
    jz .name_done
    inc rcx
    jmp .copy_name
.name_done:
    mov byte [rdi + rcx], 0

    mov rax, [current_dir]
    cmp qword [rax + NODE_CHILDREN], 0
    jne .append_sibling
    mov [rax + NODE_CHILDREN], r13
    jmp .return_node

.append_sibling:
    mov rax, [rax + NODE_CHILDREN]
.find_tail:
    cmp qword [rax + NODE_NEXT], 0
    je .attach_tail
    mov rax, [rax + NODE_NEXT]
    jmp .find_tail
.attach_tail:
    mov [rax + NODE_NEXT], r13

.return_node:
    mov rax, r13
    jmp .done

.error:
    xor rax, rax

.done:
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

unlink_node:
    mov r8, [rdi + NODE_PARENT]
    test r8, r8
    jz .done
    mov r9, [r8 + NODE_CHILDREN]
    cmp r9, rdi
    jne .find_prev
    mov rax, [rdi + NODE_NEXT]
    mov [r8 + NODE_CHILDREN], rax
    ret
.find_prev:
    test r9, r9
    jz .done
    cmp [r9 + NODE_NEXT], rdi
    je .found_prev
    mov r9, [r9 + NODE_NEXT]
    jmp .find_prev
.found_prev:
    mov rax, [rdi + NODE_NEXT]
    mov [r9 + NODE_NEXT], rax
.done:
    ret

allocate_fd:
    xor rcx, rcx
.loop:
    cmp rcx, MAX_OPEN_FILES
    jge .none
    cmp qword [fd_table + rcx * 8], 0
    je .found
    inc rcx
    jmp .loop
.found:
    mov rax, rcx
    ret
.none:
    mov rax, -1
    ret

section .rodata
readme_name    db 'readme.txt', 0
readme_content db 'Welcome to OS Shell (x86-64 NASM Kernel).', 10
               db 'Type help to see available interactive commands.', 0

section .data
current_dir dq 0

section .bss
root_dir     resb NODE_STRUCT_SIZE
fd_table     resq MAX_OPEN_FILES
fd_pos_table resq MAX_OPEN_FILES
