[BITS 64]
[GLOBAL shell_init]

extern console_clear
extern console_write_string
extern console_write_char
extern console_write_line
extern console_read_line
extern memory_get_stats
extern interrupt_get_ticks
extern fs_open
extern fs_close
extern fs_read
extern fs_write
extern fs_mkdir
extern fs_remove
extern fs_list_current_dir
extern process_list
extern process_kill
extern sysinfo_get_cpu_vendor
extern sysinfo_get_cpu_brand
extern sysinfo_get_uptime
extern utils_strcmp
extern utils_strlen
extern utils_atoi
extern utils_itoa

COMMAND_BUFFER_SIZE equ 256
IO_BUFFER_SIZE      equ 4096
NUM_BUFFER_SIZE     equ 32

O_RDONLY            equ 0
O_WRONLY            equ 1
O_CREAT             equ 4
O_TRUNC             equ 16

section .text

shell_init:
    push rbp
    mov rbp, rsp

    call console_clear
    mov rdi, welcome_msg
    call console_write_line
    mov rdi, hint_msg
    call console_write_line

.command_loop:
    mov rdi, prompt
    call console_write_string

    mov rdi, command_buffer
    mov rsi, COMMAND_BUFFER_SIZE
    call console_read_line

    mov rdi, command_buffer
    call process_command
    jmp .command_loop

process_command:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13

    call skip_whitespace
    mov rbx, rax
    cmp byte [rbx], 0
    je .done

    mov rdi, rbx
    call get_token
    mov r12, rax
    mov rdi, rdx
    call skip_whitespace
    mov rbx, rax

    mov rdi, r12
    mov rsi, cmd_help
    call utils_strcmp
    test rax, rax
    jz .do_help

    mov rdi, r12
    mov rsi, cmd_clear
    call utils_strcmp
    test rax, rax
    jz .do_clear

    mov rdi, r12
    mov rsi, cmd_echo
    call utils_strcmp
    test rax, rax
    jz .do_echo

    mov rdi, r12
    mov rsi, cmd_ls
    call utils_strcmp
    test rax, rax
    jz .do_ls

    mov rdi, r12
    mov rsi, cmd_mkdir
    call utils_strcmp
    test rax, rax
    jz .do_mkdir

    mov rdi, r12
    mov rsi, cmd_touch
    call utils_strcmp
    test rax, rax
    jz .do_touch

    mov rdi, r12
    mov rsi, cmd_write
    call utils_strcmp
    test rax, rax
    jz .do_write

    mov rdi, r12
    mov rsi, cmd_cat
    call utils_strcmp
    test rax, rax
    jz .do_cat

    mov rdi, r12
    mov rsi, cmd_rm
    call utils_strcmp
    test rax, rax
    jz .do_rm

    mov rdi, r12
    mov rsi, cmd_ps
    call utils_strcmp
    test rax, rax
    jz .do_ps

    mov rdi, r12
    mov rsi, cmd_kill
    call utils_strcmp
    test rax, rax
    jz .do_kill

    mov rdi, r12
    mov rsi, cmd_sysinfo
    call utils_strcmp
    test rax, rax
    jz .do_sysinfo

    mov rdi, r12
    mov rsi, cmd_mem
    call utils_strcmp
    test rax, rax
    jz .do_mem

    mov rdi, r12
    mov rsi, cmd_uptime
    call utils_strcmp
    test rax, rax
    jz .do_uptime

    mov rdi, r12
    mov rsi, cmd_exit
    call utils_strcmp
    test rax, rax
    jz .do_exit

    mov rdi, r12
    mov rsi, cmd_shutdown
    call utils_strcmp
    test rax, rax
    jz .do_exit

    mov rdi, unknown_cmd_msg
    call console_write_string
    mov rdi, r12
    call console_write_line
    jmp .done

.do_help:
    mov rdi, help_msg
    call console_write_line
    jmp .done

.do_clear:
    call console_clear
    jmp .done

.do_echo:
    mov rdi, rbx
    call console_write_line
    jmp .done

.do_ls:
    call cmd_handler_ls
    jmp .done

.do_mkdir:
    mov rdi, rbx
    call cmd_handler_mkdir
    jmp .done

.do_touch:
    mov rdi, rbx
    call cmd_handler_touch
    jmp .done

.do_write:
    mov rdi, rbx
    call cmd_handler_write
    jmp .done

.do_cat:
    mov rdi, rbx
    call cmd_handler_cat
    jmp .done

.do_rm:
    mov rdi, rbx
    call cmd_handler_rm
    jmp .done

.do_ps:
    call cmd_handler_ps
    jmp .done

.do_kill:
    mov rdi, rbx
    call cmd_handler_kill
    jmp .done

.do_sysinfo:
    call cmd_handler_sysinfo
    jmp .done

.do_mem:
    call cmd_handler_mem
    jmp .done

.do_uptime:
    call cmd_handler_uptime
    jmp .done

.do_exit:
    call cmd_handler_exit

.done:
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

skip_whitespace:
    mov rax, rdi
.loop:
    cmp byte [rax], ' '
    je .advance
    cmp byte [rax], 9
    je .advance
    ret
.advance:
    inc rax
    jmp .loop

get_token:
    push rbx
    push rcx

    call skip_whitespace
    mov rbx, rax
    mov rcx, rbx

.find_end:
    cmp byte [rcx], 0
    je .found
    cmp byte [rcx], ' '
    je .found
    cmp byte [rcx], 9
    je .found
    inc rcx
    jmp .find_end

.found:
    mov al, [rcx]
    mov byte [rcx], 0
    mov rdx, rcx
    test al, al
    jz .done
    inc rdx

.done:
    mov rax, rbx
    pop rcx
    pop rbx
    ret

cmd_handler_ls:
    push rbp
    mov rbp, rsp

    mov rdi, io_buffer
    mov rsi, IO_BUFFER_SIZE
    call fs_list_current_dir
    test rax, rax
    jz .empty

    mov rdi, io_buffer
    call console_write_string
    jmp .done

.empty:
    mov rdi, empty_dir_msg
    call console_write_line

.done:
    pop rbp
    ret

cmd_handler_mkdir:
    push rbp
    mov rbp, rsp
    push rbx

    call get_token
    mov rbx, rax
    cmp byte [rbx], 0
    je .missing_arg

    mov rdi, rbx
    call fs_mkdir
    test rax, rax
    jnz .failed

    mov rdi, mkdir_ok_msg
    call console_write_string
    mov rdi, rbx
    call console_write_line
    jmp .done

.missing_arg:
    mov rdi, mkdir_usage_msg
    call console_write_line
    jmp .done

.failed:
    mov rdi, mkdir_err_msg
    call console_write_line

.done:
    pop rbx
    pop rbp
    ret

cmd_handler_touch:
    push rbp
    mov rbp, rsp
    push rbx

    call get_token
    mov rbx, rax
    cmp byte [rbx], 0
    je .missing_arg

    mov rdi, rbx
    mov rsi, O_CREAT | O_WRONLY
    call fs_open
    cmp rax, 0
    jl .failed

    mov rdi, rax
    call fs_close

    mov rdi, touch_ok_msg
    call console_write_string
    mov rdi, rbx
    call console_write_line
    jmp .done

.missing_arg:
    mov rdi, touch_usage_msg
    call console_write_line
    jmp .done

.failed:
    mov rdi, file_err_msg
    call console_write_line

.done:
    pop rbx
    pop rbp
    ret

cmd_handler_write:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13

    call get_token
    mov rbx, rax
    mov rdi, rdx
    call skip_whitespace
    mov r12, rax

    cmp byte [rbx], 0
    je .missing_arg

    mov rdi, rbx
    mov rsi, O_CREAT | O_WRONLY | O_TRUNC
    call fs_open
    cmp rax, 0
    jl .failed
    mov r13, rax

    mov rdi, r12
    call utils_strlen
    mov rdx, rax
    mov rdi, r13
    mov rsi, r12
    call fs_write

    mov rdi, r13
    call fs_close

    mov rdi, write_ok_msg
    call console_write_string
    mov rdi, rbx
    call console_write_line
    jmp .done

.missing_arg:
    mov rdi, write_usage_msg
    call console_write_line
    jmp .done

.failed:
    mov rdi, file_err_msg
    call console_write_line

.done:
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

cmd_handler_cat:
    push rbp
    mov rbp, rsp
    push rbx
    push r12

    call get_token
    mov rbx, rax
    cmp byte [rbx], 0
    je .missing_arg

    mov rdi, rbx
    mov rsi, O_RDONLY
    call fs_open
    cmp rax, 0
    jl .not_found
    mov r12, rax

    mov rdi, r12
    mov rsi, io_buffer
    mov rdx, IO_BUFFER_SIZE - 1
    call fs_read
    cmp rax, 0
    jl .read_done
    mov byte [io_buffer + rax], 0

    mov rdi, io_buffer
    call console_write_line

.read_done:
    mov rdi, r12
    call fs_close
    jmp .done

.missing_arg:
    mov rdi, cat_usage_msg
    call console_write_line
    jmp .done

.not_found:
    mov rdi, cat_err_msg
    call console_write_line

.done:
    pop r12
    pop rbx
    pop rbp
    ret

cmd_handler_rm:
    push rbp
    mov rbp, rsp
    push rbx

    call get_token
    mov rbx, rax
    cmp byte [rbx], 0
    je .missing_arg

    mov rdi, rbx
    call fs_remove
    test rax, rax
    jnz .failed

    mov rdi, rm_ok_msg
    call console_write_string
    mov rdi, rbx
    call console_write_line
    jmp .done

.missing_arg:
    mov rdi, rm_usage_msg
    call console_write_line
    jmp .done

.failed:
    mov rdi, rm_err_msg
    call console_write_line

.done:
    pop rbx
    pop rbp
    ret

cmd_handler_ps:
    push rbp
    mov rbp, rsp

    mov rdi, ps_header_msg
    call console_write_line

    mov rdi, io_buffer
    mov rsi, IO_BUFFER_SIZE
    call process_list

    mov rdi, io_buffer
    call console_write_string

    pop rbp
    ret

cmd_handler_kill:
    push rbp
    mov rbp, rsp
    push rbx

    call get_token
    mov rbx, rax
    cmp byte [rbx], 0
    je .missing_arg

    mov rdi, rbx
    call utils_atoi
    mov rdi, rax
    call process_kill
    test rax, rax
    jnz .failed

    mov rdi, kill_ok_msg
    call console_write_string
    mov rdi, rbx
    call console_write_line
    jmp .done

.missing_arg:
    mov rdi, kill_usage_msg
    call console_write_line
    jmp .done

.failed:
    mov rdi, kill_err_msg
    call console_write_line

.done:
    pop rbx
    pop rbp
    ret

cmd_handler_sysinfo:
    push rbp
    mov rbp, rsp
    push r12

    mov rdi, sysinfo_title
    call console_write_line

    mov rdi, sysinfo_cpu_lbl
    call console_write_string
    call sysinfo_get_cpu_brand
    cmp byte [rax], 0
    jne .print_cpu
    call sysinfo_get_cpu_vendor
.print_cpu:
    mov rdi, rax
    call skip_whitespace
    mov rdi, rax
    call console_write_line

    call cmd_handler_mem
    call cmd_handler_uptime

    pop r12
    pop rbp
    ret

cmd_handler_mem:
    push rbp
    mov rbp, rsp
    push r12
    push r13
    push r14

    call memory_get_stats
    mov r12, rax
    mov r13, rdx
    mov r14, rcx

    mov rdi, mem_lbl
    call console_write_string

    mov rdi, num_buffer
    mov rsi, r13
    call utils_itoa
    mov rdi, rax
    call console_write_string

    mov rdi, mem_sep
    call console_write_string

    mov rdi, num_buffer
    mov rsi, r12
    call utils_itoa
    mov rdi, rax
    call console_write_string

    mov rdi, mem_free_open
    call console_write_string

    mov rdi, num_buffer
    mov rsi, r14
    call utils_itoa
    mov rdi, rax
    call console_write_string

    mov rdi, mem_free_close
    call console_write_line

    pop r14
    pop r13
    pop r12
    pop rbp
    ret

cmd_handler_uptime:
    push rbp
    mov rbp, rsp
    push r12
    push r13

    call sysinfo_get_uptime
    mov r12, rax
    call interrupt_get_ticks
    mov r13, rax

    mov rdi, uptime_lbl
    call console_write_string

    mov rdi, num_buffer
    mov rsi, r12
    call utils_itoa
    mov rdi, rax
    call console_write_string

    mov rdi, uptime_mid
    call console_write_string

    mov rdi, num_buffer
    mov rsi, r13
    call utils_itoa
    mov rdi, rax
    call console_write_string

    mov rdi, uptime_end
    call console_write_line

    pop r13
    pop r12
    pop rbp
    ret

cmd_handler_exit:
    mov rdi, exit_msg
    call console_write_line

    mov dx, 0x604
    mov ax, 0x2000
    out dx, ax

    mov dx, 0xB004
    mov ax, 0x2000
    out dx, ax

.halt:
    cli
    hlt
    jmp .halt

section .rodata
cmd_help     db 'help', 0
cmd_clear    db 'clear', 0
cmd_echo     db 'echo', 0
cmd_ls       db 'ls', 0
cmd_mkdir    db 'mkdir', 0
cmd_touch    db 'touch', 0
cmd_write    db 'write', 0
cmd_cat      db 'cat', 0
cmd_rm       db 'rm', 0
cmd_ps       db 'ps', 0
cmd_kill     db 'kill', 0
cmd_sysinfo  db 'sysinfo', 0
cmd_mem      db 'mem', 0
cmd_uptime   db 'uptime', 0
cmd_exit     db 'exit', 0
cmd_shutdown db 'shutdown', 0

welcome_msg  db 'OS Shell x86-64 (Long Mode)', 0
hint_msg     db 'Type help for available commands.', 0
prompt       db 'shell> ', 0
help_msg     db 'Available commands:', 10
             db '  help              - Show this help message', 10
             db '  clear             - Clear the screen', 10
             db '  echo <text>       - Print text', 10
             db '  ls                - List directory entries', 10
             db '  mkdir <dir>       - Create a directory', 10
             db '  touch <file>      - Create an empty file', 10
             db '  write <file> <txt>- Write text to a file', 10
             db '  cat <file>        - Display file contents', 10
             db '  rm <name>         - Remove a file or empty directory', 10
             db '  ps                - List active processes', 10
             db '  kill <pid>        - Terminate a process by PID', 10
             db '  sysinfo           - Show CPU, heap, and uptime', 10
             db '  mem               - Show heap memory usage', 10
             db '  uptime            - Show kernel uptime and PIT ticks', 10
             db '  exit | shutdown   - Power off the system', 0

unknown_cmd_msg db 'Unknown command: ', 0
empty_dir_msg   db '(empty)', 0
mkdir_ok_msg    db 'Created directory: ', 0
mkdir_usage_msg db 'Usage: mkdir <dir>', 0
mkdir_err_msg   db 'Error: cannot create directory', 0
touch_ok_msg    db 'Created file: ', 0
touch_usage_msg db 'Usage: touch <file>', 0
write_ok_msg    db 'Wrote file: ', 0
write_usage_msg db 'Usage: write <file> <text>', 0
file_err_msg    db 'Error: file operation failed', 0
cat_usage_msg   db 'Usage: cat <file>', 0
cat_err_msg     db 'Error: file not found', 0
rm_ok_msg       db 'Removed: ', 0
rm_usage_msg    db 'Usage: rm <name>', 0
rm_err_msg      db 'Error: cannot remove entry', 0
ps_header_msg   db '  PID  STATE  NAME', 0
kill_ok_msg     db 'Killed process: ', 0
kill_usage_msg  db 'Usage: kill <pid>', 0
kill_err_msg    db 'Error: cannot kill process', 0
sysinfo_title   db 'OS Shell x86-64', 0
sysinfo_cpu_lbl db 'CPU: ', 0
mem_lbl         db 'Heap: ', 0
mem_sep         db ' / ', 0
mem_free_open   db ' bytes (', 0
mem_free_close  db ' free)', 0
uptime_lbl      db 'Uptime: ', 0
uptime_mid      db 's (', 0
uptime_end      db ' ticks)', 0
exit_msg        db 'Shutting down OS Shell...', 0

section .bss
command_buffer resb COMMAND_BUFFER_SIZE
io_buffer      resb IO_BUFFER_SIZE
num_buffer     resb NUM_BUFFER_SIZE
