%include "colon.inc"

section .data

; An empty input line searches for this empty key
colon "", empty_key
db "empty key value", 0

; Regular keys
colon "alpha entry", alpha_value
db "description of alpha entry", 0

colon "beta entry", beta_value
db "description of beta entry", 0

colon "gamma entry", gamma_value
db "description of gamma entry", 0


; Different letter case
colon "ORBITAL_CODE", orbital_upper_value
db "uppercase key", 0

colon "orbital_code", orbital_lower_value
db "lowercase key", 0

colon "MixEd42", mixed_case_value
db "mixed case key with digits", 0


; Special characters and digits
colon "42-code@", special_value
db "digits and special symbols", 0

colon "dash_dot/slash", punctuation_value
db "punctuation in the key", 0

colon "7", single_digit_value
db "single digit key", 0

colon "314159", digits_value
db "key made only of digits", 0


; Single-character key
colon "q", single_char_value
db "one character key", 0


; Empty value
colon "no_value", empty_value
db 0


; Multiple spaces inside the key
colon "key   with    gaps", spaces_value
db "key containing repeated spaces", 0


; Path-like key
colon "docs/manual/readme.md", path_value
db "path-like key", 0


; Unicode keys
colon "тестовый_ид", russian_value
db "key written in Russian", 0

colon "🚀_launch", emoji_value
db "key containing an emoji", 0


; 254-character key
colon "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx", key_254_value
db "254-byte key", 0


; 255-character key
colon "yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy", key_255_value
db "255-byte key", 0
