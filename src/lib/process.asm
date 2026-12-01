[BITS 64]
[GLOBAL process_init]
[GLOBAL process_create]
[GLOBAL process_exit]
[GLOBAL process_wait]
[GLOBAL process_sleep]
[GLOBAL process_yield]
[GLOBAL process_get_pid]
[GLOBAL process_get_ppid]
[GLOBAL process_list]
[GLOBAL process_kill]
[GLOBAL process_schedule]

extern memory_alloc
extern memory_free
extern memory_set

MAX_PROCESSES            equ 64
PROCESS_ENTRY_SIZE       equ 128
PROCESS_STACK_SIZE       equ 16384

PROCESS_STATE_UNUSED     equ 0
PROCESS_STATE_READY      equ 1
PROCESS_STATE_RUNNING    equ 2
PROCESS_STATE_SLEEPING   equ 3
PROCESS_STATE_WAITING    equ 4
PROCESS_STATE_TERMINATED equ 5

PROCESS_STATE_OFFSET     equ 0
PROCESS_ENTRY_OFFSET     equ 8
PROCESS_STACK_OFFSET     equ 16
PROCESS_SP_OFFSET        equ 24
PROCESS_PRIORITY_OFFSET  equ 32
PROCESS_PARENT_OFFSET    equ 40
PROCESS_SLEEP_OFFSET     equ 48
PROCESS_WAITING_OFFSET   equ 56
PROCESS_NAME_OFFSET      equ 64
PROCESS_NAME_MAX         equ 63

section .text

process_init:
    push rbp
    mov rbp, rsp

    mov rdi, process_table
    xor rsi, rsi
    mov rdx, MAX_PROCESSES * PROCESS_ENTRY_SIZE
    call memory_set

    mov qword [process_table + PROCESS_STATE_OFFSET], PROCESS_STATE_RUNNING
    mov qword [process_table + PROCESS_PARENT_OFFSET], 0
    mov qword [process_table + PROCESS_STACK_OFFSET], 0
    lea rdi, [process_table + PROCESS_NAME_OFFSET]
    mov rsi, kernel_process_name
    call copy_name_bounded

    mov rax, PROCESS_ENTRY_SIZE
    add rax, process_table
    mov qword [rax + PROCESS_STATE_OFFSET], PROCESS_STATE_RUNNING
    mov qword [rax + PROCESS_PARENT_OFFSET], 0
    mov qword [rax + PROCESS_STACK_OFFSET], 0
    lea rdi, [rax + PROCESS_NAME_OFFSET]
    mov rsi, shell_process_name
    call copy_name_bounded

    mov qword [current_pid], 1
    mov qword [next_pid], 2

    pop rbp
    ret

process_create:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14

    mov rbx, rdi
    mov r12, rsi
    mov r13, rdx

    call find_free_process
    cmp rax, -1
    je .no_slot
    mov r14, rax

    imul rax, PROCESS_ENTRY_SIZE
    add rax, process_table
    mov qword [rax + PROCESS_STATE_OFFSET], PROCESS_STATE_READY
    mov qword [rax + PROCESS_ENTRY_OFFSET], rbx
    mov qword [rax + PROCESS_PRIORITY_OFFSET], r13
    mov rdx, [current_pid]
    mov qword [rax + PROCESS_PARENT_OFFSET], rdx

    lea rdi, [rax + PROCESS_NAME_OFFSET]
    mov rsi, r12
    call copy_name_bounded

    mov rdi, PROCESS_STACK_SIZE
    call memory_alloc
    test rax, rax
    jz .stack_fail

    mov rcx, r14
    imul rcx, PROCESS_ENTRY_SIZE
    add rcx, process_table
    mov [rcx + PROCESS_STACK_OFFSET], rax
    add rax, PROCESS_STACK_SIZE - 8
    mov qword [rax], process_exit
    sub rax, 128
    mov [rcx + PROCESS_SP_OFFSET], rax

    mov rax, r14
    jmp .done

.stack_fail:
    mov rax, r14
    imul rax, PROCESS_ENTRY_SIZE
    add rax, process_table
    mov qword [rax + PROCESS_STATE_OFFSET], PROCESS_STATE_UNUSED
.no_slot:
    mov rax, -1

.done:
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

process_exit:
    mov rax, [current_pid]
    imul rax, PROCESS_ENTRY_SIZE
    add rax, process_table
    mov qword [rax + PROCESS_STATE_OFFSET], PROCESS_STATE_TERMINATED
    ret

process_wait:
    mov rax, -1
    ret

process_sleep:
    ret

process_yield:
    ret

process_schedule:
    ret

process_get_pid:
    mov rax, [current_pid]
    ret

process_get_ppid:
    mov rax, [current_pid]
    imul rax, PROCESS_ENTRY_SIZE
    add rax, process_table
    mov rax, [rax + PROCESS_PARENT_OFFSET]
    ret

process_list:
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
    lea r15, [rbx + r12 - 1]
    mov rdi, rbx

.loop:
    cmp r14, MAX_PROCESSES
    jge .terminate

    mov rax, r14
    imul rax, PROCESS_ENTRY_SIZE
    add rax, process_table
    cmp qword [rax + PROCESS_STATE_OFFSET], PROCESS_STATE_UNUSED
    je .next

    lea rcx, [rdi + 32]
    cmp rcx, r15
    jae .terminate

    mov byte [rdi], ' '
    mov byte [rdi + 1], ' '
    add rdi, 2

    push rax
    mov rsi, r14
    call append_number
    pop rax

    mov byte [rdi], ' '
    mov byte [rdi + 1], ' '
    add rdi, 2

    push rax
    mov rsi, [rax + PROCESS_STATE_OFFSET]
    call append_state
    pop rax

    mov byte [rdi], ' '
    mov byte [rdi + 1], ' '
    add rdi, 2

    lea rsi, [rax + PROCESS_NAME_OFFSET]
    call append_string_bounded

    cmp rdi, r15
    jae .terminate
    mov byte [rdi], 10
    inc rdi
    inc r13

.next:
    inc r14
    jmp .loop

.terminate:
    mov byte [rdi], 0

.done:
    mov rax, r13
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

process_kill:
    push rbp
    mov rbp, rsp
    push rbx

    cmp rdi, 1
    jl .error
    cmp rdi, MAX_PROCESSES
    jge .error
    cmp rdi, [current_pid]
    je .error

    imul rbx, rdi, PROCESS_ENTRY_SIZE
    add rbx, process_table
    cmp qword [rbx + PROCESS_STATE_OFFSET], PROCESS_STATE_UNUSED
    je .error

    mov rdi, [rbx + PROCESS_STACK_OFFSET]
    test rdi, rdi
    jz .clear_slot
    call memory_free

.clear_slot:
    mov qword [rbx + PROCESS_STACK_OFFSET], 0
    mov qword [rbx + PROCESS_STATE_OFFSET], PROCESS_STATE_UNUSED
    xor rax, rax
    jmp .done

.error:
    mov rax, -1

.done:
    pop rbx
    pop rbp
    ret

find_free_process:
    mov rax, [next_pid]
    xor rcx, rcx
.loop:
    cmp rcx, MAX_PROCESSES
    jge .none
    mov rdx, rax
    imul rdx, PROCESS_ENTRY_SIZE
    add rdx, process_table
    cmp qword [rdx + PROCESS_STATE_OFFSET], PROCESS_STATE_UNUSED
    je .found
    inc rax
    cmp rax, MAX_PROCESSES
    jl .next
    mov rax, 1
.next:
    inc rcx
    jmp .loop
.found:
    mov rdx, rax
    inc rdx
    cmp rdx, MAX_PROCESSES
    jl .store_next
    mov rdx, 1
.store_next:
    mov [next_pid], rdx
    ret
.none:
    mov rax, -1
    ret

copy_name_bounded:
    xor rcx, rcx
.loop:
    cmp rcx, PROCESS_NAME_MAX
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

append_number:
    push rbx
    push rcx
    push rdx
    test rsi, rsi
    jnz .nonzero
    mov byte [rdi], '0'
    inc rdi
    jmp .done
.nonzero:
    mov rax, rsi
    mov rbx, 10
    xor rcx, rcx
    sub rsp, 32
.div_loop:
    xor rdx, rdx
    div rbx
    add dl, '0'
    mov [rsp + rcx], dl
    inc rcx
    test rax, rax
    jnz .div_loop
    dec rcx
.copy_loop:
    mov al, [rsp + rcx]
    mov [rdi], al
    inc rdi
    dec rcx
    jns .copy_loop
    add rsp, 32
.done:
    pop rdx
    pop rcx
    pop rbx
    ret

append_state:
    cmp rsi, PROCESS_STATE_READY
    je .ready
    cmp rsi, PROCESS_STATE_RUNNING
    je .running
    cmp rsi, PROCESS_STATE_SLEEPING
    je .sleeping
    cmp rsi, PROCESS_STATE_WAITING
    je .waiting
    cmp rsi, PROCESS_STATE_TERMINATED
    je .terminated
    mov rsi, state_unknown
    jmp append_string_bounded
.ready:
    mov rsi, state_ready
    jmp append_string_bounded
.running:
    mov rsi, state_running
    jmp append_string_bounded
.sleeping:
    mov rsi, state_sleeping
    jmp append_string_bounded
.waiting:
    mov rsi, state_waiting
    jmp append_string_bounded
.terminated:
    mov rsi, state_terminated
    jmp append_string_bounded

append_string_bounded:
.loop:
    mov al, [rsi]
    test al, al
    jz .done
    cmp rdi, r15
    jae .done
    mov [rdi], al
    inc rdi
    inc rsi
    jmp .loop
.done:
    ret

section .rodata
state_ready         db 'READY', 0
state_running       db 'RUN  ', 0
state_sleeping      db 'SLEEP', 0
state_waiting       db 'WAIT ', 0
state_terminated    db 'TERM ', 0
state_unknown       db 'UNK  ', 0
kernel_process_name db 'kernel', 0
shell_process_name  db 'shell', 0

section .data
current_pid dq 0
next_pid    dq 2

section .bss
process_table resb MAX_PROCESSES * PROCESS_ENTRY_SIZE
