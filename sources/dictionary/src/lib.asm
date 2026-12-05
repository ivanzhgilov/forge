section .text

global exit
global string_length
global print_string
global print_char
global print_newline
global print_uint
global print_int
global string_equals
global read_char
global read_word
global parse_uint
global parse_int
global string_copy


; Принимает код возврата и завершает текущий процесс
exit:
    mov  rax, 60
    syscall


; Принимает указатель на нуль-терминированную строку, возвращает её длину
string_length:
    xor  rax, rax

.counter:
    cmp  byte [rdi + rax], 0
    je   .end
    inc  rax
    jmp  .counter

.end:
    ret


; Принимает указатель на нуль-терминированную строку, выводит её в stdout
print_string:
    push rdi
    call string_length
    pop  rsi

    mov  rdx, rax
    mov  rax, 1
    mov  rdi, 1
    syscall
    ret


; Принимает код символа и выводит его в stdout
print_char:
    push rdi

    mov  rax, 1
    mov  rdi, 1
    mov  rdx, 1
    mov  rsi, rsp
    syscall

    pop  rdi
    ret


; Переводит строку (выводит символ с кодом 0xA)
print_newline:
    mov  rdi, 0xA
    jmp  print_char


; Выводит беззнаковое 8-байтовое число в десятичном формате
; Совет: выделите место в стеке и храните там результаты деления
; Не забудьте перевести цифры в их ASCII коды
print_uint:
    sub  rsp, 24

    mov  rax, rdi
    mov  r8,  10

    mov  byte [rsp + 23], 0
    lea  rsi, [rsp + 23]

.loop:
    xor  rdx, rdx
    div  r8

    add  dl, '0'
    dec  rsi
    mov  [rsi], dl

    test rax, rax
    jnz  .loop

    mov  rdi, rsi
    call print_string

    add  rsp, 24
    ret


; Выводит знаковое 8-байтовое число в десятичном формате
print_int:
    test rdi, rdi
    jns  .print

    push rdi
    mov  rdi, '-'
    call print_char
    pop  rdi

    neg  rdi

.print:
    jmp  print_uint


; Принимает два указателя на нуль-терминированные строки,
; возвращает 1 если они равны, 0 иначе
string_equals:
    mov  eax, 1

.loop:
    mov  cl, [rdi]
    mov  dl, [rsi]

    cmp  cl, dl
    jne  .not_equal

    test cl, cl
    jz   .ret

    inc  rdi
    inc  rsi
    jmp  .loop

.not_equal:
    xor  eax, eax

.ret:
    ret


; Читает один символ из stdin и возвращает его.
; Возвращает 0 если достигнут конец потока
read_char:
    sub  rsp, 1

    xor  eax, eax
    xor  edi, edi
    mov  rsi, rsp
    mov  rdx, 1
    syscall

    test rax, rax
    jle  .eof

    movzx eax, byte [rsp]
    jmp  .ret

.eof:
    xor  eax, eax

.ret:
    add  rsp, 1
    ret


; Принимает адрес начала буфера и размер буфера
; Читает в буфер слово из stdin, пропуская пробельные символы в начале
; Пробельные символы: пробел 0x20, табуляция 0x9 и перевод строки 0xA
; Останавливается и возвращает 0 если слово слишком большое для буфера
; При успехе возвращает адрес буфера в rax, длину слова в rdx
; При неудаче возвращает 0 в rax
; Эта функция должна дописывать к слову нуль-терминатор
read_word:
    test rsi, rsi
    jz   .error

    push r12
    push r13
    push rbx

    xor  rbx, rbx
    mov  r12, rdi
    mov  r13, rsi

.skip_spaces:
    call read_char

    cmp  al, 0x20
    je   .skip_spaces

    cmp  al, 0x09
    je   .skip_spaces

    cmp  al, 0x0A
    je   .skip_spaces

    test al, al
    jz   .error

    dec  r13

.loop:
    test al, al
    jz   .end

    cmp  al, 0x20
    je   .end

    cmp  al, 0x09
    je   .end

    cmp  al, 0x0A
    je   .end

    cmp  rbx, r13
    jae  .error

    mov  [r12 + rbx], al
    inc  rbx

    call read_char
    jmp  .loop

.end:
    mov  byte [r12 + rbx], 0
    mov  rax, r12
    mov  rdx, rbx
    jmp  .ret

.error:
    xor  eax, eax
    xor  edx, edx

.ret:
    pop  rbx
    pop  r13
    pop  r12
    ret


; Принимает указатель на строку, пытается прочитать из её начала
; беззнаковое число
; Возвращает в rax число, в rdx его длину в символах
; rdx = 0 если число прочитать не удалось
parse_uint:
    xor  eax, eax
    xor  edx, edx
    xor  ecx, ecx

.loop:
    mov  cl, [rdi]

    cmp  cl, '0'
    jb   .end

    cmp  cl, '9'
    ja   .end

    sub  cl, '0'
    imul rax, 10
    jo .overflow
    add  rax, rcx
    jo .overflow

    inc  rdx
    inc  rdi
    jmp  .loop

.overflow:
    xor  rax, rax
    xor  rdx, rdx
    jmp  .end

.end:
    ret


; Принимает указатель на строку, пытается прочитать из её начала
; знаковое число
; Если есть знак, пробелы между ним и числом не разрешены
; Возвращает в rax число, в rdx его длину в символах
; включая знак, если он был
; rdx = 0 если число прочитать не удалось
parse_int:
    push r12

    xor  r12d, r12d        ; 0 = без знака, 1 = '+', 2 = '-'
    mov  al, [rdi]

    cmp  al, '+'
    je   .plus

    cmp  al, '-'
    je   .minus

    jmp  .parse

.plus:
    mov  r12b, 1
    inc  rdi
    jmp  .parse

.minus:
    mov  r12b, 2
    inc  rdi

.parse:
    call parse_uint

    test rdx, rdx
    jz   .ret

    test r12b, r12b
    jz   .ret

    inc  rdx

    cmp  r12b, 2
    jne  .ret

    neg  rax

.ret:
    pop  r12
    ret


; Принимает указатель на строку, указатель на буфер и длину буфера
; Копирует строку в буфер
; Возвращает длину строки если она умещается в буфер, иначе 0
string_copy:
    xor  rax, rax

.loop:
    cmp  rax, rdx
    je   .error

    mov  cl, [rdi + rax]
    mov  [rsi + rax], cl

    test cl, cl
    jz   .ret

    inc  rax
    jmp  .loop

.error:
    xor  eax, eax

.ret:
    ret

