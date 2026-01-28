; Keyboard input handling for C64 LISP
; Handles character input, line editing, and special keys

; CIA keyboard constants
CIA1_PRA       = $DC00
CIA1_PRB       = $DC01

; Keyboard matrix
KEY_MATRIX:
    ; Row 0: DELETE, 3, 5, 7, 9, +, £, 1
    !byte $14, $33, $35, $37, $39, $2B, $1C, $31
    ; Row 1: RETURN, W, R, Y, I, P, *, ARROW_LEFT
    !byte $0D, $57, $52, $59, $49, $50, $2A, $1F
    ; Row 2: RIGHT, A, D, G, J, L, ;, CTRL
    !byte $1D, $41, $44, $47, $4A, $4C, $3B, $80
    ; Row 3: F7, 4, 6, 8, 0, -, HOME, 2
    !byte $87, $34, $36, $38, $30, $2D, $13, $32
    ; Row 4: F1, Z, C, B, M, ., SHIFT, SPACE
    !byte $85, $5A, $43, $42, $4D, $2E, $81, $20
    ; Row 5: F3, S, F, H, K, :, =, COMMODORE
    !byte $86, $53, $46, $48, $4B, $3A, $3D, $82
    ; Row 6: F5, E, T, U, O, @, ARROW_UP, Q
    !byte $88, $45, $54, $55, $4F, $40, $1E, $51
    ; Row 7: DOWN, SHIFT, X, V, N, ,, /, STOP
    !byte $11, $81, $58, $56, $4E, $2C, $2F, $03

; Zero page variables
input_buffer   = $A0    ; Input buffer pointer (2 bytes)
input_length   = $A2    ; Current input length
input_pos      = $A3    ; Current cursor position in input
max_input      = $A4    ; Maximum input length
key_repeat     = $A5    ; Key repeat counter
last_key       = $A6    ; Last key pressed

; Input buffer (256 bytes)
INPUT_BUFFER_START = $0300

init_keyboard:
    ; Initialize input variables
    lda #<INPUT_BUFFER_START
    sta input_buffer
    lda #>INPUT_BUFFER_START
    sta input_buffer+1
    
    lda #0
    sta input_length
    sta input_pos
    sta key_repeat
    sta last_key
    
    lda #80             ; Maximum input length
    sta max_input
    
    rts

; Read a complete expression from keyboard
; Output: Carry set if valid input, carry clear if error
;         Input stored in INPUT_BUFFER_START
read_expression:
    ; Clear input buffer
    lda #0
    sta input_length
    sta input_pos
    
    ; Clear input buffer memory
    ldy #0
    lda #0
clear_input:
    sta INPUT_BUFFER_START,y
    iny
    cpy #$80            ; Clear 128 bytes
    bne clear_input

read_loop:
    ; Get a keypress
    jsr get_keypress
    bcc read_loop       ; No key pressed, continue waiting
    
    ; Process the key
    cmp #$0D            ; Return key?
    beq read_complete
    cmp #$14            ; Delete key?
    beq read_delete
    cmp #$03            ; Stop/Break key?
    beq read_abort
    
    ; Regular character
    jsr add_to_input
    jmp read_loop

read_complete:
    ; Add null terminator
    ldy input_length
    lda #0
    sta INPUT_BUFFER_START,y
    
    ; Check for valid input (not empty)
    lda input_length
    beq read_loop       ; Empty input, continue
    
    sec                 ; Success
    rts

read_delete:
    jsr delete_from_input
    jmp read_loop

read_abort:
    clc                 ; Abort
    rts

; Add character to input buffer
; Input: A = character to add
add_to_input:
    ; Check if buffer is full
    lda input_length
    cmp max_input
    beq add_done        ; Buffer full
    
    ; Add character to buffer
    ldy input_length
    sta INPUT_BUFFER_START,y
    
    ; Echo character to screen
    jsr print_char
    
    ; Update length
    inc input_length
    
add_done:
    rts

; Delete character from input buffer
delete_from_input:
    ; Check if buffer is empty
    lda input_length
    beq delete_done
    
    ; Remove character from buffer
    dec input_length
    ldy input_length
    lda #0
    sta INPUT_BUFFER_START,y
    
    ; Echo backspace to screen
    lda #$08
    jsr print_char
    
delete_done:
    rts

; Get a keypress from the keyboard
; Output: Carry set if key pressed, A = key code
;         Carry clear if no key pressed
get_keypress:
    ; Scan keyboard matrix
    ldx #0              ; Row counter
    
scan_rows:
    ; Set up row to scan
    lda row_masks,x
    sta CIA1_PRA
    
    ; Read column data
    lda CIA1_PRB
    eor #$FF            ; Invert bits (pressed keys = 1)
    
    ; Check each column
    ldy #0
scan_cols:
    ror                 ; Rotate bit into carry
    bcc next_col        ; No key pressed in this column
    
    ; Key pressed - calculate key code
    pha                 ; Save remaining column data
    
    ; Calculate key position: row * 8 + column
    txa
    asl                 ; *2
    asl                 ; *4
    asl                 ; *8
    clc
    adc #0              ; Add column (Y is already correct)
    
    ; Get character from key matrix
    tay
    lda KEY_MATRIX,y
    
    ; Handle shift modifications
    jsr handle_shift
    
    ; Check for key repeat
    cmp last_key
    bne new_key
    
    ; Same key as before - check repeat delay
    inc key_repeat
    lda key_repeat
    cmp #10             ; Repeat delay
    bcc no_repeat
    lda #5              ; Reset to shorter repeat
    sta key_repeat
    jmp key_ready

new_key:
    sta last_key
    lda #0
    sta key_repeat

key_ready:
    pla                 ; Clean stack
    sec                 ; Key available
    rts

no_repeat:
    pla                 ; Clean stack
    clc                 ; No key (repeat delay)
    rts

next_col:
    iny
    cpy #8
    bne scan_cols
    
    ; Move to next row
    inx
    cpx #8
    bne scan_rows
    
    ; No key pressed
    lda #0
    sta last_key
    sta key_repeat
    clc
    rts

; Handle shift key modifications
handle_shift:
    ; Check if shift is pressed (simplified)
    ; For a full implementation, we'd check the shift key state
    ; and modify characters accordingly
    
    ; Basic uppercase conversion
    cmp #$61            ; 'a'
    bcc shift_done
    cmp #$7B            ; 'z'+1
    bcs shift_done
    sbc #$20            ; Convert to uppercase
    
shift_done:
    rts

; Row masks for keyboard scanning
row_masks:
    !byte $FE, $FD, $FB, $F7, $EF, $DF, $BF, $7F

; Wait for a specific key to be pressed
; Input: A = key to wait for
wait_for_key:
    sta $99             ; Store target key
wait_loop:
    jsr get_keypress
    bcc wait_loop
    cmp $99
    bne wait_loop
    rts

; Check if a specific key is currently pressed
; Input: A = key to check
; Output: Carry set if pressed
is_key_pressed:
    ; Simplified implementation
    jsr get_keypress
    bcc not_pressed
    cmp #$00            ; Compare with input key (parameter in A)
    beq key_pressed
not_pressed:
    clc
    rts
key_pressed:
    sec
    rts