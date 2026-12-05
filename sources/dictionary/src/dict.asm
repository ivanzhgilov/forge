section .text

%include "lib.inc"
%include "colon.inc"

global find_word
; find_word(rdi: *key, rsi: *dict_start) -> rax: *element
find_word:
    push rbx
    push r12
    sub  rsp, 8

    mov  rbx, rsi
    mov  r12, rdi

.loop:
    test rbx, rbx
    jz   .fail

    mov  rdi, [rbx + KEY_OFFSET] ; element key
    mov  rsi, r12                ; searched key

    call string_equals
    test rax, rax
    jnz  .success

    mov  rbx, [rbx + NEXT_OFFSET] ; next element address

    jmp  .loop

.success:
    mov  rax, rbx
    jmp  .ret

.fail:
    xor  eax, eax

.ret:
    add  rsp, 8
    pop  r12
    pop  rbx
    ret
