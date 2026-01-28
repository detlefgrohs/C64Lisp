; LISP Parser for C64
; Handles tokenization and parsing of LISP expressions

; Token types
TOKEN_LPAREN   = $01
TOKEN_RPAREN   = $02
TOKEN_ATOM     = $03
TOKEN_NUMBER   = $04
TOKEN_STRING   = $05
TOKEN_QUOTE    = $06
TOKEN_EOF      = $FF

; Parser state
parse_ptr      = $B0    ; Current position in input (2 bytes)
parse_end      = $B2    ; End of input (2 bytes)
token_type     = $B4    ; Current token type
token_value    = $B5    ; Current token value (2 bytes)
paren_depth    = $B7    ; Parenthesis depth counter

init_parser:
    lda #0
    sta paren_depth
    rts

; Parse an expression from the input buffer
; Input: INPUT_BUFFER_START contains the expression
; Output: Carry set if successful, parsed expression in A,X
;         Carry clear if parse error
parse_expression:
    ; Initialize parser state
    lda #<INPUT_BUFFER_START
    sta parse_ptr
    lda #>INPUT_BUFFER_START
    sta parse_ptr+1
    
    ; Find end of input
    ldy #0
find_end:
    lda INPUT_BUFFER_START,y
    beq found_end
    iny
    bne find_end
found_end:
    tya
    clc
    adc #<INPUT_BUFFER_START
    sta parse_end
    lda #>INPUT_BUFFER_START
    adc #0
    sta parse_end+1
    
    ; Reset parenthesis depth
    lda #0
    sta paren_depth
    
    ; Parse the expression
    jsr parse_expr
    
    rts

; Parse a single expression
; Output: Carry set if successful, expression in A,X
parse_expr:
    ; Skip whitespace
    jsr skip_whitespace
    
    ; Check for end of input
    jsr at_end
    bcc parse_expr_eof
    
    ; Get next token
    jsr next_token
    bcc parse_expr_error
    
    ; Check token type
    lda token_type
    cmp #TOKEN_LPAREN
    beq parse_list
    cmp #TOKEN_ATOM
    beq parse_atom
    cmp #TOKEN_NUMBER
    beq parse_number
    cmp #TOKEN_STRING
    beq parse_string
    cmp #TOKEN_QUOTE
    beq parse_quote
    
    ; Unknown token
    clc
    rts

parse_expr_eof:
    ; Return NIL for EOF
    lda #0
    tax
    sec
    rts

parse_expr_error:
    clc
    rts

; Parse a list (parenthesized expression)
parse_list:
    inc paren_depth
    
    ; Skip opening paren (already consumed)
    
    ; Check for empty list
    jsr skip_whitespace
    jsr peek_char
    cmp #')'
    bne parse_list_elements
    
    ; Empty list - consume closing paren and return NIL
    jsr next_char
    dec paren_depth
    lda #0
    tax
    sec
    rts

parse_list_elements:
    ; Parse first element
    jsr parse_expr
    bcc parse_list_error
    
    ; Save first element (CAR)
    pha
    txa
    pha
    
    ; Parse rest of list (CDR)
    jsr parse_list_rest
    bcc parse_list_error2
    
    ; Create CONS cell
    ; CDR is in A,X; CAR is on stack
    sta $90             ; Save CDR
    stx $91
    pla                 ; Get CAR high
    tax
    pla                 ; Get CAR low
    ldy $90             ; Get CDR low
    jsr create_cons
    
    dec paren_depth
    rts

parse_list_error2:
    pla                 ; Clean stack
    pla
parse_list_error:
    clc
    rts

; Parse the rest of a list (after first element)
parse_list_rest:
    jsr skip_whitespace
    
    ; Check for end of list
    jsr peek_char
    cmp #')'
    bne parse_more_elements
    
    ; End of list - consume closing paren and return NIL
    jsr next_char
    lda #0
    tax
    sec
    rts

parse_more_elements:
    ; Parse next element
    jsr parse_expr
    bcc parse_rest_error
    
    ; Save element
    pha
    txa
    pha
    
    ; Parse rest recursively
    jsr parse_list_rest
    bcc parse_rest_error2
    
    ; Create CONS cell
    sta $90             ; Save rest
    stx $91
    pla                 ; Get element high
    tax
    pla                 ; Get element low
    ldy $90             ; Get rest low
    jsr create_cons
    
    sec
    rts

parse_rest_error2:
    pla                 ; Clean stack
    pla
parse_rest_error:
    clc
    rts

; Parse an atom
parse_atom:
    ; Token value points to the atom string
    lda token_value
    ldx token_value+1
    jsr create_atom
    rts

; Parse a number
parse_number:
    ; Token value contains the number
    lda token_value
    ldx token_value+1
    jsr create_number
    rts

; Parse a string literal
parse_string:
    ; Token value points to the string
    lda token_value
    ldx token_value+1
    jsr create_string
    rts

; Parse a quoted expression
parse_quote:
    ; Parse the quoted expression
    jsr parse_expr
    bcc parse_quote_error
    
    ; Create (quote expr) structure
    ; For simplicity, we'll just return the expression marked as quoted
    ; In a full implementation, we'd create a proper quote structure
    sec
    rts

parse_quote_error:
    clc
    rts

; Get the next token from input
; Output: Carry set if token found, token type in token_type
next_token:
    jsr skip_whitespace
    
    ; Check for end of input
    jsr at_end
    bcc next_token_eof
    
    ; Get current character
    jsr peek_char
    
    ; Check for special characters
    cmp #'('
    beq token_lparen
    cmp #')'
    beq token_rparen
    cmp #$27            ; Single quote
    beq token_quote
    cmp #$22            ; Double quote
    beq token_string
    
    ; Check for number
    jsr is_digit
    bcs token_number
    
    ; Must be an atom
    jsr token_atom
    rts

next_token_eof:
    lda #TOKEN_EOF
    sta token_type
    sec
    rts

token_lparen:
    jsr next_char       ; Consume the '('
    lda #TOKEN_LPAREN
    sta token_type
    sec
    rts

token_rparen:
    jsr next_char       ; Consume the ')'
    lda #TOKEN_RPAREN
    sta token_type
    sec
    rts

token_quote:
    jsr next_char       ; Consume the quote
    lda #TOKEN_QUOTE
    sta token_type
    sec
    rts

token_string:
    ; Parse string literal
    jsr next_char       ; Consume opening quote
    
    ; Find closing quote and extract string
    lda parse_ptr
    sta token_value
    lda parse_ptr+1
    sta token_value+1
    
find_string_end:
    jsr peek_char
    cmp #$22            ; Closing quote
    beq found_string_end
    jsr at_end
    bcc string_error    ; Unterminated string
    jsr next_char
    jmp find_string_end

found_string_end:
    jsr next_char       ; Consume closing quote
    lda #TOKEN_STRING
    sta token_type
    sec
    rts

string_error:
    clc
    rts

token_number:
    ; Parse number
    lda parse_ptr
    sta token_value
    lda parse_ptr+1
    sta token_value+1
    
    lda #0
    sta $90             ; Number accumulator low
    sta $91             ; Number accumulator high

parse_number_loop:
    jsr peek_char
    jsr is_digit
    bcc number_done
    
    ; Multiply accumulator by 10 and add digit
    ; acc = acc * 10 + (char - '0')
    
    ; char - '0'
    sec
    sbc #'0'
    pha
    
    ; acc * 10
    lda $90
    asl                 ; *2
    sta $92
    lda $91
    rol
    sta $93
    
    lda $92
    asl                 ; *4
    sta $94
    lda $93
    rol
    sta $95
    
    lda $92
    asl                 ; *8
    sta $92
    lda $93
    rol
    sta $93
    
    lda $94
    clc
    adc $92             ; *4 + *8 = *10 (low)
    sta $90
    lda $95
    adc $93             ; *10 (high)
    sta $91
    
    ; Add digit
    pla
    clc
    adc $90
    sta $90
    lda $91
    adc #0
    sta $91
    
    jsr next_char
    jmp parse_number_loop

number_done:
    ; Store result
    lda $90
    sta token_value
    lda $91
    sta token_value+1
    
    lda #TOKEN_NUMBER
    sta token_type
    sec
    rts

token_atom:
    ; Parse atom (identifier)
    lda parse_ptr
    sta token_value
    lda parse_ptr+1
    sta token_value+1

parse_atom_loop:
    jsr peek_char
    jsr is_atom_char
    bcc atom_done
    jsr next_char
    jmp parse_atom_loop

atom_done:
    lda #TOKEN_ATOM
    sta token_type
    sec
    rts

; Utility functions

; Skip whitespace characters
skip_whitespace:
skip_ws_loop:
    jsr at_end
    bcc skip_ws_done
    jsr peek_char
    cmp #$20            ; Space
    beq skip_ws_char
    cmp #$09            ; Tab
    beq skip_ws_char
    cmp #$0D            ; CR
    beq skip_ws_char
    cmp #$0A            ; LF
    beq skip_ws_char
    jmp skip_ws_done
skip_ws_char:
    jsr next_char
    jmp skip_ws_loop
skip_ws_done:
    rts

; Get next character without advancing pointer
; Output: A = character, carry set if valid
peek_char:
    jsr at_end
    bcc peek_end
    ldy #0
    lda (parse_ptr),y
    sec
    rts
peek_end:
    lda #0
    clc
    rts

; Get next character and advance pointer
; Output: A = character, carry set if valid
next_char:
    jsr at_end
    bcc next_end
    ldy #0
    lda (parse_ptr),y
    inc parse_ptr
    bne next_no_carry
    inc parse_ptr+1
next_no_carry:
    sec
    rts
next_end:
    lda #0
    clc
    rts

; Check if at end of input
; Output: Carry set if NOT at end
at_end:
    lda parse_ptr
    cmp parse_end
    lda parse_ptr+1
    sbc parse_end+1
    bcc not_at_end
    clc                 ; At end
    rts
not_at_end:
    sec                 ; Not at end
    rts

; Check if character is a digit
; Input: A = character
; Output: Carry set if digit
is_digit:
    cmp #'0'
    bcc not_digit
    cmp #'9'+1
    bcs not_digit
    sec
    rts
not_digit:
    clc
    rts

; Check if character is valid for atoms
; Input: A = character
; Output: Carry set if valid atom character
is_atom_char:
    ; Check for whitespace and special characters
    cmp #$20            ; Space
    beq not_atom_char
    cmp #$09            ; Tab
    beq not_atom_char
    cmp #$0D            ; CR
    beq not_atom_char
    cmp #$0A            ; LF
    beq not_atom_char
    cmp #'('
    beq not_atom_char
    cmp #')'
    beq not_atom_char
    cmp #$27            ; Quote
    beq not_atom_char
    cmp #$22            ; Double quote
    beq not_atom_char
    
    ; Valid atom character
    sec
    rts
not_atom_char:
    clc
    rts