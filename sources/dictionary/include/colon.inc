%ifndef COLON_INC
%define COLON_INC

%define NEXT_OFFSET  0
%define KEY_OFFSET   8
%define VALUE_OFFSET 16

%define dict_head 0

%macro colon 2
%xdefine prev_section __SECT__

section .rodata

%%key:
    db  %1, 0

section .data

%%entry:
    dq  dict_head
    dq  %%key
    dq  %2

prev_section
%2:
%xdefine dict_head %%entry

%undef prev_section

%endmacro

%endif
