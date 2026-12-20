; nasm_linux.asm: порт nasm.asm под Linux x86-64 (System V ABI)
; nasm -f elf64 nasm_linux.asm -o nasm_linux.o
; gcc nasm_linux.o -o nasm_linux -static -s
;
; Алгоритм тот же, что в nasm.asm: xorshift32, побайтовое сравнение строк,
; свой strdup, итеративные вставка и поиск, рекурсивное освобождение.
; Отличия от Windows-версии:
; - аргументы в rdi/rsi/rdx, а не rcx/rdx/r8; нет shadow space;
;   значения, которые живут через вызовы libc, лежат в rbx/r12-r15;
; - вместо GetStdHandle/WriteConsoleA write(1, ...), вместо GetTickCount
;   и QueryPerformanceCounter clock_gettime(CLOCK_MONOTONIC);
; - generate_random_string портит rdx, поэтому выбор операции 0..9
;   сохраняется заранее (в nasm.asm до исправления вставок было ~3%, а не 20%).

default rel

N_INITIAL       equ 1200000
N_OPERATIONS    equ 1200000
STR_LEN         equ 24
CHARSET_LEN     equ 62
CLOCK_MONOTONIC equ 1

section .data
    fmt_filling     db "Заполнение дерева ", 0
    fmt_dot         db ".", 0
    fmt_newline     db 10, 0
    fmt_time        db "Время: %.2f секунд", 10, 0
    fmt_sum         db "Контрольная сумма: %lu", 10, 0

    charset         db "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", 0

    align 8
    one_e9          dq 1000000000.0

section .bss
    alignb 16
    root            resq 1
    rng_state       resd 1
    alignb 8
    checksum        resq 1              ; сумма результатов поиска
    alignb 16
    ts_start        resq 2              ; struct timespec { tv_sec, tv_nsec }
    ts_end          resq 2
    alignb 16
    temp_str        resb STR_LEN + 1

section .text
    extern malloc
    extern free
    extern printf
    extern write
    extern clock_gettime

global main

; ================ ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ ================

; Длина строки: rdi = строка, rax = длина
str_len:
    mov rax, rdi
.next:
    cmp byte [rax], 0
    je .done
    inc rax
    jmp .next
.done:
    sub rax, rdi
    ret

; Вывод строки: rdi = строка
print_string:
    push rbx
    mov rbx, rdi
    call str_len
    mov rdx, rax                ; длина
    mov rsi, rbx                ; буфер
    mov edi, 1                  ; stdout
    call write wrt ..plt
    pop rbx
    ret

; Псевдослучайное число (xorshift32): eax
rand_int:
    mov eax, [rng_state]
    mov edx, eax
    shl edx, 13
    xor eax, edx
    mov edx, eax
    shr edx, 17
    xor eax, edx
    mov edx, eax
    shl edx, 5
    xor eax, edx
    mov [rng_state], eax
    ret

; Случайная строка в temp_str: rax = temp_str. Портит rcx, rdx, rsi, rdi.
generate_random_string:
    push rbx
    lea rdi, [temp_str]
    lea rsi, [charset]
    mov ecx, STR_LEN

.loop:
    call rand_int
    xor edx, edx
    mov ebx, CHARSET_LEN
    div ebx                     ; edx = остаток (0-61)

    mov al, [rsi + rdx]
    mov [rdi], al
    inc rdi
    dec ecx
    jnz .loop

    mov byte [rdi], 0
    pop rbx
    lea rax, [temp_str]
    ret

; Копирование строки: rdi = строка, rax = копия (или 0)
str_dup:
    push rbx
    push r12
    push r13

    mov r12, rdi                ; исходная строка
    call str_len
    mov rbx, rax                ; длина строки

    lea rdi, [rax + 1]          ; +1 для нуля
    call malloc wrt ..plt
    test rax, rax
    jz .error

    mov r13, rax                ; начало копии
    mov rdi, rax
    mov rsi, r12
    mov rcx, rbx

    test rcx, rcx
    jz .zero_len

.copy:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .copy

.zero_len:
    mov byte [rdi], 0
    mov rax, r13
    jmp .done

.error:
    xor eax, eax

.done:
    pop r13
    pop r12
    pop rbx
    ret

; Сравнение строк: rdi = a, rsi = b, eax = -1 / 0 / 1
str_cmp:
    push rbx
    mov rax, rdi
    mov rbx, rsi

.loop:
    mov cl, [rax]
    mov dl, [rbx]
    test cl, cl
    jz .check_dl
    test dl, dl
    jz .greater

    cmp cl, dl
    jl .less
    jg .greater

    inc rax
    inc rbx
    jmp .loop

.check_dl:
    test dl, dl
    jz .equal

.less:
    mov eax, -1
    jmp .done

.greater:
    mov eax, 1
    jmp .done

.equal:
    xor eax, eax

.done:
    pop rbx
    ret

; ================ СТРУКТУРА УЗЛА ДЕРЕВА ================
; [0] key, [8] value, [16] left, [24] right

; Создание узла: rdi = ключ, rsi = значение, rax = узел (или 0)
create_node:
    push rbx
    push r12
    push r13

    mov rbx, rdi                ; ключ
    mov r12, rsi                ; значение

    mov edi, 32
    call malloc wrt ..plt
    test rax, rax
    jz .error

    mov r13, rax                ; новый узел

    mov rdi, rbx
    call str_dup
    test rax, rax
    jz .free_node

    mov [r13], rax              ; key
    mov [r13 + 8], r12          ; value
    xor eax, eax
    mov [r13 + 16], rax         ; left = NULL
    mov [r13 + 24], rax         ; right = NULL

    mov rax, r13
    jmp .done

.free_node:
    mov rdi, r13
    call free wrt ..plt
.error:
    xor eax, eax
.done:
    pop r13
    pop r12
    pop rbx
    ret

; Вставка: rdi = &root, rsi = ключ, rdx = значение
insert_node:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 8                  ; выравнивание стека на 16

    mov r12, rdi                ; &root
    mov r13, rsi                ; ключ
    mov rbx, rdx                ; значение

    mov rax, [r12]
    test rax, rax
    jnz .not_empty

    mov rdi, r13
    mov rsi, rbx
    call create_node
    mov [r12], rax
    jmp .done

.not_empty:
    mov r14, [r12]              ; current = root

.search_loop:
    mov rdi, r13
    mov rsi, [r14]
    call str_cmp

    test eax, eax
    je .update
    js .go_left

.go_right:
    mov rax, [r14 + 24]
    test rax, rax
    jz .insert_right
    mov r14, rax
    jmp .search_loop

.go_left:
    mov rax, [r14 + 16]
    test rax, rax
    jz .insert_left
    mov r14, rax
    jmp .search_loop

.update:
    mov [r14 + 8], rbx
    jmp .done

.insert_left:
    mov rdi, r13
    mov rsi, rbx
    call create_node
    mov [r14 + 16], rax
    jmp .done

.insert_right:
    mov rdi, r13
    mov rsi, rbx
    call create_node
    mov [r14 + 24], rax

.done:
    add rsp, 8
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; Поиск: rdi = root, rsi = ключ, rax = значение (или 0)
find_node:
    push rbx
    push r12
    sub rsp, 8

    mov r12, rdi                ; current
    mov rbx, rsi                ; ключ

.search:
    test r12, r12
    jz .not_found

    mov rdi, rbx
    mov rsi, [r12]
    call str_cmp

    test eax, eax
    je .found
    js .left

.right:
    mov r12, [r12 + 24]
    jmp .search

.left:
    mov r12, [r12 + 16]
    jmp .search

.found:
    mov rax, [r12 + 8]
    jmp .end

.not_found:
    xor eax, eax

.end:
    add rsp, 8
    pop r12
    pop rbx
    ret

; Освобождение дерева: rdi = узел
free_tree:
    push rbx

    test rdi, rdi
    jz .done

    mov rbx, rdi

    mov rdi, [rbx + 16]
    call free_tree

    mov rdi, [rbx + 24]
    call free_tree

    mov rdi, [rbx]
    call free wrt ..plt

    mov rdi, rbx
    call free wrt ..plt

.done:
    pop rbx
    ret

; ================ ОСНОВНАЯ ПРОГРАММА ================

main:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 8                  ; выравнивание стека на 16

    ; Инициализация RNG от часов (xorshift32 не должен стартовать с нуля)
    mov edi, CLOCK_MONOTONIC
    lea rsi, [ts_start]
    call clock_gettime wrt ..plt
    mov eax, [ts_start + 8]
    xor eax, [ts_start]
    or eax, 1
    mov [rng_state], eax

    ; Начало отсчёта времени
    mov edi, CLOCK_MONOTONIC
    lea rsi, [ts_start]
    call clock_gettime wrt ..plt

    lea rdi, [fmt_filling]
    call print_string

    ; Заполнение дерева
    xor r14, r14                ; i = 0
    lea r12, [root]             ; &root

.fill_loop:
    inc r14
    cmp r14, N_INITIAL
    jg .fill_done

    call generate_random_string
    mov r13, rax

    mov rdi, r12                ; &root
    mov rsi, r13                ; ключ
    mov rdx, r14                ; значение
    call insert_node

    ; Точка каждые 100000 итераций
    mov rax, r14
    xor edx, edx
    mov ecx, 100000
    div rcx
    test edx, edx
    jnz .no_dot

    lea rdi, [fmt_dot]
    call print_string

.no_dot:
    jmp .fill_loop

.fill_done:
    lea rdi, [fmt_newline]
    call print_string

    ; Основные операции
    xor r13, r13                ; ops = 0

.operations_loop:
    cmp r13, N_OPERATIONS
    jge .operations_done

    ; Случайное число 0-9
    call rand_int
    xor edx, edx
    mov ecx, 10
    div ecx                     ; edx = 0..9
    mov r15d, edx               ; generate_random_string портит rdx

    call generate_random_string
    mov r14, rax

    cmp r15d, 4
    jle .do_find                ; 0-4: поиск (~50%)
    cmp r15d, 6
    jle .do_insert              ; 5-6: вставка (~20%)

    jmp .do_find2               ; 7-9: имитация удаления (поиск) (~30%)

.do_insert:
    mov rdi, r12                ; &root
    mov rsi, r14                ; ключ
    lea rdx, [r13 + 10000000]   ; значение = ops + 10000000
    call insert_node
    jmp .next_op

.do_find:
    mov rdi, [root]
    mov rsi, r14
    call find_node
    add [checksum], rax
    jmp .next_op

.do_find2:
    mov rdi, [root]
    mov rsi, r14
    call find_node
    add [checksum], rax

.next_op:
    inc r13
    jmp .operations_loop

.operations_done:
    mov edi, CLOCK_MONOTONIC
    lea rsi, [ts_end]
    call clock_gettime wrt ..plt

    ; Время в секундах: (sec_end - sec_start) + (nsec_end - nsec_start) / 1e9
    mov rax, [ts_end]
    sub rax, [ts_start]
    cvtsi2sd xmm0, rax
    mov rax, [ts_end + 8]
    sub rax, [ts_start + 8]
    cvtsi2sd xmm1, rax
    divsd xmm1, [one_e9]
    addsd xmm0, xmm1

    lea rdi, [fmt_time]
    mov eax, 1                  ; один аргумент в xmm-регистрах
    call printf wrt ..plt

    lea rdi, [fmt_sum]
    mov rsi, [checksum]
    xor eax, eax
    call printf wrt ..plt

    mov rdi, [root]
    call free_tree

    xor eax, eax
    add rsp, 8
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
