[BITS 64]
[GLOBAL sysinfo_init]
[GLOBAL sysinfo_get_cpu_info]
[GLOBAL sysinfo_get_memory_info]
[GLOBAL sysinfo_get_uptime]
[GLOBAL sysinfo_get_load_avg]
[GLOBAL sysinfo_get_disk_info]
[GLOBAL sysinfo_get_cpu_vendor]
[GLOBAL sysinfo_get_cpu_brand]

extern memory_copy
extern memory_get_stats
extern interrupt_get_ticks

cpu_info_size    equ 128
memory_info_size equ 48
disk_info_size   equ 24

section .text

sysinfo_init:
    push rbp
    mov rbp, rsp

    call detect_cpu
    call refresh_memory_info

    pop rbp
    ret

sysinfo_get_cpu_vendor:
    mov rax, cpu_info
    ret

sysinfo_get_cpu_brand:
    lea rax, [cpu_info + 32]
    ret

sysinfo_get_cpu_info:
    push rbp
    mov rbp, rsp
    push rbx
    push r12

    mov rbx, rdi
    mov r12, rsi
    cmp r12, cpu_info_size
    jle .copy
    mov r12, cpu_info_size

.copy:
    mov rdi, rbx
    mov rsi, cpu_info
    mov rdx, r12
    call memory_copy
    mov rax, r12

    pop r12
    pop rbx
    pop rbp
    ret

sysinfo_get_memory_info:
    push rbp
    mov rbp, rsp
    push rbx
    push r12

    mov rbx, rdi
    mov r12, rsi
    call refresh_memory_info

    cmp r12, memory_info_size
    jle .copy
    mov r12, memory_info_size

.copy:
    mov rdi, rbx
    mov rsi, memory_info
    mov rdx, r12
    call memory_copy
    mov rax, r12

    pop r12
    pop rbx
    pop rbp
    ret

sysinfo_get_uptime:
    call interrupt_get_ticks
    mov rcx, 100
    xor rdx, rdx
    div rcx
    ret

sysinfo_get_load_avg:
    mov rax, [load_avg]
    mov [rdi], rax
    mov rax, [load_avg + 8]
    mov [rdi + 8], rax
    mov rax, [load_avg + 16]
    mov [rdi + 16], rax
    mov rax, 24
    ret

sysinfo_get_disk_info:
    push rbp
    mov rbp, rsp
    push rbx
    push r12

    mov rbx, rdi
    mov r12, rsi
    cmp r12, disk_info_size
    jle .copy
    mov r12, disk_info_size

.copy:
    mov rdi, rbx
    mov rsi, disk_info
    mov rdx, r12
    call memory_copy
    mov rax, r12

    pop r12
    pop rbx
    pop rbp
    ret

detect_cpu:
    push rbp
    mov rbp, rsp
    push rbx

    xor eax, eax
    cpuid
    mov [cpu_info], ebx
    mov [cpu_info + 4], edx
    mov [cpu_info + 8], ecx
    mov byte [cpu_info + 12], 0

    mov eax, 1
    cpuid
    mov [cpu_info + 16], eax
    mov [cpu_info + 20], edx
    mov [cpu_info + 24], ecx

    mov eax, 0x80000000
    cpuid
    cmp eax, 0x80000004
    jb .no_brand

    mov eax, 0x80000002
    cpuid
    mov [cpu_info + 32], eax
    mov [cpu_info + 36], ebx
    mov [cpu_info + 40], ecx
    mov [cpu_info + 44], edx

    mov eax, 0x80000003
    cpuid
    mov [cpu_info + 48], eax
    mov [cpu_info + 52], ebx
    mov [cpu_info + 56], ecx
    mov [cpu_info + 60], edx

    mov eax, 0x80000004
    cpuid
    mov [cpu_info + 64], eax
    mov [cpu_info + 68], ebx
    mov [cpu_info + 72], ecx
    mov [cpu_info + 76], edx
    mov byte [cpu_info + 80], 0
    jmp .done

.no_brand:
    mov byte [cpu_info + 32], 0

.done:
    pop rbx
    pop rbp
    ret

refresh_memory_info:
    call memory_get_stats
    mov [memory_info], rax
    mov [memory_info + 8], rcx
    mov [memory_info + 16], rdx
    mov qword [memory_info + 24], 0
    mov qword [memory_info + 32], 0
    mov [memory_info + 40], rcx
    ret

section .data
cpu_info    times cpu_info_size db 0
memory_info times memory_info_size db 0
disk_info   times disk_info_size db 0
load_avg    dq 0, 0, 0
