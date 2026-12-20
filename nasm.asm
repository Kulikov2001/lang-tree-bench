; tree_benchmark_final.asm
; nasm -f win64 tree_benchmark_final.asm -o tree_benchmark.obj
; gcc tree_benchmark.obj -o tree_benchmark.exe -static -O2 -lkernel32 -luser32 -lmsvcrt

section .data
    ; Константы
    N_INITIAL       equ 1200000
    N_OPERATIONS    equ 1200000
    STR_LEN         equ 24
    
    ; Формат вывода
    fmt_filling     db "Заполнение дерева ", 0
    fmt_dot         db ".", 0
    fmt_newline     db 13, 10, 0
    fmt_time        db "Время: %.2f секунд", 13, 10, 0
    fmt_sum         db "Контрольная сумма: %llu", 13, 10, 0
    
    ; Символы для генерации строк
    charset         db "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", 0
    charset_len     equ 62
    
    ; Глобальные переменные
    align 8
    root            dq 0
    rng_state       dd 123456789
    freq            dq 0
    start_time      dq 0
    end_time        dq 0
    checksum        dq 0    ; сумма результатов поиска
    
    ; Буфер для временных строк
    align 16
    temp_str        times STR_LEN + 1 db 0

section .text
    ; Импорт функций - теперь как обычные внешние функции
    extern GetStdHandle
    extern WriteConsoleA
    extern GetTickCount
    extern QueryPerformanceFrequency
    extern QueryPerformanceCounter
    extern malloc
    extern free
    extern printf

global main

; ================ ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ ================

; Длина строки
strlen:
    mov rax, rcx
.next:
    cmp byte [rax], 0
    je .done
    inc rax
    jmp .next
.done:
    sub rax, rcx
    ret

; Вывод строки
print_string:
    push rbx
    push rsi
    push rdi
    sub rsp, 48          ; Shadow space (32) + align (8) + locals
    
    mov rsi, rcx        ; сохраняем указатель на строку
    
    ; Получаем handle stdout
    mov ecx, -11        ; STD_OUTPUT_HANDLE
    call GetStdHandle
    mov rdi, rax        ; сохраняем handle
    
    ; Получаем длину строки
    mov rcx, rsi
    call strlen
    mov r8, rax         ; длина строки
    
    ; Выводим строку
    lea r9, [rsp+40]    ; lpNumberOfCharsWritten
    mov qword [r9], 0   ; обнуляем счетчик
    
    mov rcx, rdi        ; hConsoleOutput
    mov rdx, rsi        ; lpBuffer
    ; r8 уже установлен    ; nNumberOfCharsToWrite
    call WriteConsoleA
    
    add rsp, 48
    pop rdi
    pop rsi
    pop rbx
    ret

; Генерация псевдослучайного числа
rand_int:
    lea rax, [rel rng_state]
    mov eax, [rax]
    mov edx, eax
    shl edx, 13
    xor eax, edx
    mov edx, eax
    shr edx, 17
    xor eax, edx
    mov edx, eax
    shl edx, 5
    xor eax, edx
    lea rdx, [rel rng_state]
    mov [rdx], eax
    ret

; Генерация случайной строки
generate_random_string:
    push rbx
    push rsi
    push rdi
    push rcx
    
    lea rdi, [rel temp_str]
    lea rsi, [rel charset]
    mov rcx, STR_LEN
    
.loop:
    call rand_int
    xor rdx, rdx
    mov ebx, charset_len
    div ebx                ; edx = остаток (0-61)
    
    mov al, [rsi + rdx]
    mov [rdi], al
    inc rdi
    dec rcx
    jnz .loop
    
    mov byte [rdi], 0
    
    pop rcx
    pop rdi
    pop rsi
    pop rbx
    lea rax, [rel temp_str]
    ret

; Копирование строки
strdup:
    push rbx
    push rsi
    push rdi
    sub rsp, 32
    
    mov rsi, rcx
    call strlen
    mov rbx, rax           ; длина строки
    
    ; Выделяем память
    mov rcx, rax
    inc rcx                ; +1 для нуля
    call malloc
    test rax, rax
    jz .error
    
    mov rdi, rax
    mov rcx, rbx
    
    ; Копируем байты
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
    mov rax, rdi
    sub rax, rbx           ; возвращаем начало строки
    jmp .done
    
.error:
    xor rax, rax
    
.done:
    add rsp, 32
    pop rdi
    pop rsi
    pop rbx
    ret

; Сравнение строк
strcmp:
    push rbx
    mov rax, rcx
    mov rbx, rdx
    
.loop:
    mov cl, [rax]
    mov dl, [rbx]
    test cl, cl
    jz .check_dl
    test dl, dl
    jz .cl_not_zero
    
    cmp cl, dl
    jl .less
    jg .greater
    
    inc rax
    inc rbx
    jmp .loop

.check_dl:
    test dl, dl
    jz .equal
    jmp .less

.cl_not_zero:
    test cl, cl
    jz .equal
    jmp .greater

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

; Создание нового узла
create_node:
    push rbx
    push rsi
    push rdi
    sub rsp, 32
    
    mov rbx, rcx    ; ключ
    mov rsi, rdx    ; значение
    
    ; Выделяем память для узла (32 байта)
    mov rcx, 32
    call malloc
    test rax, rax
    jz .error
    
    mov rdi, rax    ; указатель на новый узел
    
    ; Копируем ключ
    mov rcx, rbx
    call strdup
    test rax, rax
    jz .free_node
    
    ; Заполняем структуру
    mov [rdi], rax         ; key
    mov [rdi+8], rsi       ; value
    xor rax, rax
    mov [rdi+16], rax      ; left = NULL
    mov [rdi+24], rax      ; right = NULL
    
    mov rax, rdi           ; возвращаем указатель на узел
    jmp .done

.free_node:
    mov rcx, rdi
    call free
.error:
    xor rax, rax
.done:
    add rsp, 32
    pop rdi
    pop rsi
    pop rbx
    ret

; Вставка в дерево
insert_node:
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    sub rsp, 32
    
    mov r12, rcx    ; &root
    mov r13, rdx    ; key
    mov rbx, r8     ; value
    
    ; Если дерево пустое
    mov rax, [r12]
    test rax, rax
    jnz .not_empty
    
    ; Создаем корень
    mov rcx, r13
    mov rdx, rbx
    call create_node
    mov [r12], rax
    jmp .done
    
.not_empty:
    mov rsi, [r12]  ; current = root
    
.search_loop:
    mov rdi, rsi    ; parent = current
    
    ; Сравниваем ключи
    mov rcx, r13
    mov rdx, [rsi]
    call strcmp
    
    test eax, eax
    je .update      ; ключи равны
    js .go_left     ; если отрицательный результат
    
.go_right:
    mov rsi, [rdi+24]
    test rsi, rsi
    jz .insert_right
    jmp .search_loop
    
.go_left:
    mov rsi, [rdi+16]
    test rsi, rsi
    jz .insert_left
    jmp .search_loop

.update:
    mov [rdi+8], rbx
    jmp .done

.insert_left:
    mov rcx, r13
    mov rdx, rbx
    call create_node
    mov [rdi+16], rax
    jmp .done

.insert_right:
    mov rcx, r13
    mov rdx, rbx
    call create_node
    mov [rdi+24], rax

.done:
    add rsp, 32
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    ret

; Поиск в дереве
find_node:
    push rbx
    push rsi
    sub rsp, 32
    
    mov rsi, rcx    ; current
    mov rbx, rdx    ; key
    
.search:
    test rsi, rsi
    jz .not_found
    
    mov rcx, rbx
    mov rdx, [rsi]
    call strcmp
    
    test eax, eax
    je .found
    js .left
    
.right:
    mov rsi, [rsi+24]
    jmp .search
    
.left:
    mov rsi, [rsi+16]
    jmp .search

.found:
    mov rax, [rsi+8]
    jmp .end

.not_found:
    xor rax, rax

.end:
    add rsp, 32
    pop rsi
    pop rbx
    ret

; Освобождение дерева
free_tree:
    push rbx
    sub rsp, 32
    
    test rcx, rcx
    jz .done
    
    mov rbx, rcx
    
    ; Рекурсивно освобождаем потомков
    mov rcx, [rbx+16]
    call free_tree
    
    mov rcx, [rbx+24]
    call free_tree
    
    ; Освобождаем ключ
    mov rcx, [rbx]
    call free
    
    ; Освобождаем узел
    mov rcx, rbx
    call free

.done:
    add rsp, 32
    pop rbx
    ret

; ================ ОСНОВНАЯ ПРОГРАММА ================

main:
    push rbp
    mov rbp, rsp
    sub rsp, 48
    
    ; Инициализация RNG
    call GetTickCount
    lea rdx, [rel rng_state]
    mov [rdx], eax
    
    ; Начало времени
    lea rcx, [rel freq]
    call QueryPerformanceFrequency
    
    lea rcx, [rel start_time]
    call QueryPerformanceCounter
    
    ; Вывод "Заполнение дерева "
    lea rcx, [rel fmt_filling]
    call print_string
    
    ; Заполнение дерева
    xor r14, r14        ; i = 0
    lea r12, [rel root] ; &root
    
.fill_loop:
    inc r14
    cmp r14, N_INITIAL
    jg .fill_done
    
    call generate_random_string
    mov r13, rax        ; сохраняем указатель на строку
    
    mov rcx, r12        ; &root
    mov rdx, r13        ; ключ
    mov r8, r14         ; значение
    call insert_node
    
    ; Вывод точки каждые 100000 итераций
    mov rax, r14
    xor rdx, rdx
    mov ecx, 100000
    div rcx
    test edx, edx
    jnz .no_dot
    
    lea rcx, [rel fmt_dot]
    call print_string
    
.no_dot:
    jmp .fill_loop

.fill_done:
    lea rcx, [rel fmt_newline]
    call print_string
    
    ; Основные операции
    xor r13, r13        ; ops = 0
    
.operations_loop:
    cmp r13, N_OPERATIONS
    jge .operations_done
    
    ; Генерация случайного числа 0-9
    call rand_int
    xor rdx, rdx
    mov ecx, 10
    div ecx            ; edx = 0..9
    mov [rbp-8], edx   ; generate_random_string портит rdx: сохраняем выбор

    call generate_random_string
    mov r14, rax
    mov edx, [rbp-8]   ; возвращаем выбор операции 0..9

    cmp edx, 4
    jle .do_find       ; 0-4: поиск (~50%)
    cmp edx, 6
    jle .do_insert     ; 5-6: вставка (~20%)
    
    ; 7-9: имитация удаления (поиск) (~30%)
    jmp .do_find2

.do_insert:
    mov rcx, r12        ; &root
    mov rdx, r14        ; ключ
    mov r8, r13
    add r8, 10000000    ; значение = ops + 10000000
    call insert_node
    jmp .next_op

.do_find:
    lea rax, [rel root]
    mov rcx, [rax]
    mov rdx, r14
    call find_node
    add [rel checksum], rax
    jmp .next_op

.do_find2:
    lea rax, [rel root]
    mov rcx, [rax]
    mov rdx, r14
    call find_node
    add [rel checksum], rax

.next_op:
    inc r13
    jmp .operations_loop

.operations_done:
    ; Конец времени
    lea rcx, [rel end_time]
    call QueryPerformanceCounter
    
    ; Вычисляем время в секундах
    lea rax, [rel end_time]
    mov rax, [rax]
    lea rdx, [rel start_time]
    sub rax, [rdx]
    cvtsi2sd xmm0, rax
    
    lea rax, [rel freq]
    mov rax, [rax]
    cvtsi2sd xmm1, rax
    divsd xmm0, xmm1
    
    ; Форматируем вывод
    lea rcx, [rel fmt_time]
    movq rdx, xmm0
    sub rsp, 32         ; Shadow space для printf
    call printf
    add rsp, 32

    lea rcx, [rel fmt_sum]
    lea rax, [rel checksum]
    mov rdx, [rax]
    sub rsp, 32
    call printf
    add rsp, 32
    
    ; Освобождаем память
    lea rax, [rel root]
    mov rcx, [rax]
    call free_tree
    
    ; Завершение
    xor eax, eax
    mov rsp, rbp
    pop rbp
    ret