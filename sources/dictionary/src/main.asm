%include "lib.inc"
%include "dict.inc"
%include "words.inc"

%define BUFFER_SIZE     256
%define MAX_KEY_LENGTH  (BUFFER_SIZE - 1)

section .bss

buffer:
    resb BUFFER_SIZE


section .rodata

not_found_message:
    db "Key not found", 10
not_found_message_end:
NOT_FOUND_MESSAGE_LENGTH equ not_found_message_end - not_found_message

input_too_long_message:
    db "Input too long", 10
input_too_long_message_end:
INPUT_TOO_LONG_MESSAGE_LENGTH equ input_too_long_message_end - input_too_long_message

no_input_message:
    db "No input", 10
no_input_message_end:
NO_INPUT_MESSAGE_LENGTH equ no_input_message_end - no_input_message


section .text

global _start

_start:
    and rsp, -16

    mov r12, buffer
    xor r13d, r13d

.read_loop:
    call read_char

    test al, al
    jz   .input_eof

    cmp  al, 10
    je   .input_end

    cmp  r13, MAX_KEY_LENGTH
    jae  .input_too_long

    mov  [r12 + r13], al
    inc  r13

    jmp  .read_loop

.input_eof:
    ; EOF before any bytes is different from an empty line.
    test r13, r13
    jz   .no_input

.input_end:
    mov  byte [r12 + r13], 0

    mov  rdi, r12
    mov  rsi, dict_head
    call find_word

    test rax, rax
    jz   .key_not_found

    mov  rdi, [rax + VALUE_OFFSET]
    call print_string
    call print_newline

    xor  edi, edi
    call exit

.key_not_found:
    mov  rsi, not_found_message
    mov  edx, NOT_FOUND_MESSAGE_LENGTH
    jmp  .write_error

.input_too_long:
    mov  rsi, input_too_long_message
    mov  edx, INPUT_TOO_LONG_MESSAGE_LENGTH
    jmp  .write_error

.no_input:
    mov  rsi, no_input_message
    mov  edx, NO_INPUT_MESSAGE_LENGTH

.write_error:
    mov  eax, 1
    mov  edi, 2
    syscall

    mov  edi, 1
    call exit
