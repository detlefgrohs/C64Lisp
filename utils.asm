; Utility functions for C64 LISP
; Common helper functions used throughout the interpreter

; String manipulation utilities
; Zero page variables for string operations
str_ptr1       = $D0    ; String pointer 1 (2 bytes)
str_ptr2       = $D2    ; String pointer 2 (2 bytes)
str_length     = $D4    ; String length
str_temp       = $D5    ; Temporary storage

; String length calculation
; Input: X,Y point to null-terminated string
; Output: A = length
strlen:
    stx str_ptr1
    sty str_ptr1+1
    ldy #0
strlen_loop:
    lda (str_ptr1),y
    beq strlen_done
    iny
    bne strlen_loop
    ; String too long (>255)
    ldy #$FF
strlen_done:
    tya
    rts

; String comparison
; Input: X,Y point to string1, str_ptr2 points to string2
; Output: Carry set if equal, clear if different
strcmp:
    stx str_ptr1
    sty str_ptr1+1
    ldy #0
strcmp_loop:
    lda (str_ptr1),y
    cmp (str_ptr2),y
    bne strcmp_diff
    ; Check if we reached end of both strings
    cmp #0
    beq strcmp_equal
    iny
    bne strcmp_loop
    ; Strings too long, assume different
strcmp_diff:
    clc
    rts
strcmp_equal:
    sec
    rts

; String copy
; Input: X,Y point to source, str_ptr2 points to destination
; Output: String copied to destination
strcpy:
    stx str_ptr1
    sty str_ptr1+1
    ldy #0
strcpy_loop:
    lda (str_ptr1),y
    sta (str_ptr2),y
    beq strcpy_done
    iny
    bne strcpy_loop
strcpy_done:
    rts

; Convert number to string
; Input: A,X = 16-bit number
; Output: String at str_ptr2, A = length
num_to_str:
    sta $E0             ; Save number low
    stx $E1             ; Save number high
    
    ; Handle zero case
    ora $E1
    bne num_not_zero
    ldy #0
    lda #'0'
    sta (str_ptr2),y
    iny
    lda #0
    sta (str_ptr2),y
    lda #1
    rts

num_not_zero:
    ; Convert to decimal digits (reverse order)
    ldy #0              ; Digit counter
    
num_convert_loop:
    ; Divide by 10
    jsr div16_by_10     ; Result in $E0,$E1, remainder in $E2
    
    ; Store digit
    lda $E2
    clc
    adc #'0'
    pha
    iny
    
    ; Check if done
    lda $E0
    ora $E1
    bne num_convert_loop
    
    ; Store digits in correct order
    ldx #0
num_store_loop:
    pla
    sta (str_ptr2),x
    inx
    dey
    bne num_store_loop
    
    ; Add null terminator
    lda #0
    sta (str_ptr2),x
    
    txa                 ; Return length
    rts

; Divide 16-bit number by 10
; Input: $E0,$E1 = dividend
; Output: $E0,$E1 = quotient, $E2 = remainder
div16_by_10:
    lda #0
    sta $E2             ; Clear remainder
    ldx #16             ; 16 bits to process

div16_loop:
    rol $E0             ; Rotate dividend
    rol $E1
    rol $E2             ; Rotate into remainder
    
    lda $E2
    cmp #10             ; Compare remainder with 10
    bcc div16_skip
    sbc #10             ; Subtract 10 (carry is set)
    sta $E2
    inc $E0             ; Set bit in quotient

div16_skip:
    dex
    bne div16_loop
    rts

; Convert string to number
; Input: X,Y point to string
; Output: A,X = number, carry set if valid
str_to_num:
    stx str_ptr1
    sty str_ptr1+1
    
    lda #0
    sta $E0             ; Result low
    sta $E1             ; Result high
    
    ldy #0
str_to_num_loop:
    lda (str_ptr1),y
    beq str_to_num_done
    
    ; Check if digit
    cmp #'0'
    bcc str_to_num_error
    cmp #'9'+1
    bcs str_to_num_error
    
    ; Convert digit and add to result
    sec
    sbc #'0'
    pha
    
    ; Multiply result by 10
    jsr mul16_by_10
    
    ; Add digit
    pla
    clc
    adc $E0
    sta $E0
    lda $E1
    adc #0
    sta $E1
    
    iny
    bne str_to_num_loop

str_to_num_done:
    lda $E0
    ldx $E1
    sec
    rts

str_to_num_error:
    lda #0
    tax
    clc
    rts

; Multiply 16-bit number by 10
; Input/Output: $E0,$E1 = number
mul16_by_10:
    ; Save original number
    lda $E0
    sta $E3
    lda $E1
    sta $E4
    
    ; Multiply by 2
    asl $E0
    rol $E1
    
    ; Multiply by 4 (shift again)
    asl $E0
    rol $E1
    
    ; Multiply by 8 (shift again)
    asl $E0
    rol $E1
    
    ; Add original * 2 to get * 10
    lda $E3             ; Original * 2
    asl
    clc
    adc $E0
    sta $E0
    lda $E4
    rol
    adc $E1
    sta $E1
    
    rts

; Memory utilities

; Clear memory block
; Input: X,Y = start address, A = size
clear_memory:
    stx $F0
    sty $F1
    tax                 ; Size in X
    beq clear_done
    ldy #0
    lda #0
clear_loop:
    sta ($F0),y
    iny
    dex
    bne clear_loop
clear_done:
    rts

; Copy memory block
; Input: X,Y = source, str_ptr1 = dest, A = size
copy_memory:
    stx $F0             ; Source
    sty $F1
    tax                 ; Size
    beq copy_done
    ldy #0
copy_loop:
    lda ($F0),y
    sta (str_ptr1),y
    iny
    dex
    bne copy_loop
copy_done:
    rts

; Hash function for symbol table
; Input: X,Y point to string
; Output: A = hash value (0-255)
hash_string:
    stx str_ptr1
    sty str_ptr1+1
    lda #0
    sta $F0             ; Hash accumulator
    ldy #0
hash_loop:
    lda (str_ptr1),y
    beq hash_done
    clc
    adc $F0
    asl                 ; Simple hash: sum of chars * 2
    sta $F0
    iny
    bne hash_loop
hash_done:
    lda $F0
    rts

; Random number generator (simple LFSR)
; Output: A = random byte
random:
    lda $F2             ; Random seed
    beq random_seed     ; If zero, seed it
    
    asl                 ; Shift left
    bcc random_no_xor
    eor #$1D            ; XOR with feedback polynomial
random_no_xor:
    sta $F2
    rts

random_seed:
    lda #$A3            ; Arbitrary seed
    sta $F2
    rts

; Hexadecimal output utilities
; Print byte as hex
; Input: A = byte to print
print_hex_byte:
    pha
    lsr
    lsr
    lsr
    lsr
    jsr print_hex_digit
    pla
    and #$0F
    jsr print_hex_digit
    rts

print_hex_digit:
    cmp #10
    bcc hex_digit
    clc
    adc #'A'-10
    jmp hex_print
hex_digit:
    clc
    adc #'0'
hex_print:
    jsr print_char
    rts

; Print 16-bit value as hex
; Input: A = low byte, X = high byte
print_hex_word:
    pha
    txa
    jsr print_hex_byte
    pla
    jsr print_hex_byte
    rts

; Debug utilities
; Print debug message with value
; Input: X,Y point to message string, A = value
debug_print:
    jsr print_string
    lda #':'
    jsr print_char
    lda #' '
    jsr print_char
    jsr print_hex_byte
    lda #$0D
    jsr print_char
    rts

; Assert function for debugging
; Input: Carry clear = assertion failed
; X,Y point to error message
assert:
    bcs assert_ok
    jsr print_string
    lda #$0D
    jsr print_char
    ; In a real implementation, might halt or break
assert_ok:
    rts

; Timing utilities
; Simple delay loop
; Input: A = delay count
delay:
    tax
delay_outer:
    ldy #0
delay_inner:
    dey
    bne delay_inner
    dex
    bne delay_outer
    rts

; Check for STOP key pressed
; Output: Carry set if STOP key pressed
check_stop:
    ; Read keyboard matrix for STOP key
    lda #$7F
    sta CIA1_PRA
    lda CIA1_PRB
    and #$80
    bne stop_not_pressed
    sec                 ; STOP pressed
    rts
stop_not_pressed:
    clc
    rts

; Error handling utilities
; Display error message and location
; Input: X,Y = error message, A = error code
show_error:
    pha                 ; Save error code
    jsr print_string
    lda #' '
    jsr print_char
    lda #'('
    jsr print_char
    pla                 ; Get error code
    jsr print_hex_byte
    lda #')'
    jsr print_char
    lda #$0D
    jsr print_char
    rts

; File system utilities (for future expansion)
; These would interface with disk drives or tape

; Save data to file
; Input: X,Y = filename, str_ptr1 = data, A = size
save_file:
    ; Not implemented - would use KERNAL file routines
    rts

; Load data from file
; Input: X,Y = filename, str_ptr1 = buffer
; Output: A = size loaded, carry set if success
load_file:
    ; Not implemented - would use KERNAL file routines
    clc
    rts

; Mathematical utilities
; Absolute value
; Input: A,X = signed 16-bit number
; Output: A,X = absolute value
abs16:
    ; Check if negative (high bit set)
    cpx #$80
    bcc abs_positive
    
    ; Negate the number (two's complement)
    eor #$FF
    clc
    adc #1
    pha
    txa
    eor #$FF
    adc #0
    tax
    pla
    
abs_positive:
    rts

; Find maximum of two numbers
; Input: A,X = number1, $E0,$E1 = number2
; Output: A,X = maximum
max16:
    ; Compare numbers
    cmp $E0
    txa
    sbc $E1
    bcc max_second      ; number1 < number2
    
    ; Return number1 (already in A,X)
    rts
    
max_second:
    ; Return number2
    lda $E0
    ldx $E1
    rts

; Find minimum of two numbers
; Input: A,X = number1, $E0,$E1 = number2
; Output: A,X = minimum
min16:
    ; Compare numbers
    cmp $E0
    txa
    sbc $E1
    bcs min_second      ; number1 >= number2
    
    ; Return number1 (already in A,X)
    rts
    
min_second:
    ; Return number2
    lda $E0
    ldx $E1
    rts

; Table of powers of 2 for bit operations
powers_of_2:
    !byte $01, $02, $04, $08, $10, $20, $40, $80

; Table of hex digits for conversion
hex_digits:
    !text "0123456789ABCDEF"

; Common error messages
error_out_of_memory:
    !text "OUT OF MEMORY", 0

error_syntax:
    !text "SYNTAX ERROR", 0

error_undefined:
    !text "UNDEFINED SYMBOL", 0

error_type_mismatch:
    !text "TYPE MISMATCH", 0