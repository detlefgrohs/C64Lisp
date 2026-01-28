; Screen handling for C64 LISP
; Manages text output, cursor positioning, and screen formatting

; Screen constants
SCREEN_RAM     = $0400
COLOR_RAM      = $D800
SCREEN_WIDTH   = 40
SCREEN_HEIGHT  = 25
CURSOR_CHAR    = $A0    ; Reverse space

; Zero page variables for screen
cursor_x       = $90
cursor_y       = $91
screen_ptr     = $92    ; 2 bytes
color_ptr      = $94    ; 2 bytes

init_screen:
    ; Initialize cursor position
    lda #0
    sta cursor_x
    sta cursor_y
    
    ; Set up screen pointer
    lda #<SCREEN_RAM
    sta screen_ptr
    lda #>SCREEN_RAM
    sta screen_ptr+1
    
    ; Set up color pointer
    lda #<COLOR_RAM
    sta color_ptr
    lda #>COLOR_RAM
    sta color_ptr+1
    
    ; Set default colors
    lda #14             ; Light blue text
    sta $0286           ; Current color
    
    rts

; Clear the screen
clear_screen:
    ldx #0
    lda #$20            ; Space character
clear_loop:
    sta SCREEN_RAM,x
    sta SCREEN_RAM+$100,x
    sta SCREEN_RAM+$200,x
    sta SCREEN_RAM+$300-$18,x  ; 1000 bytes total
    inx
    bne clear_loop
    
    ; Clear color RAM
    ldx #0
    lda #14             ; Light blue
clear_color_loop:
    sta COLOR_RAM,x
    sta COLOR_RAM+$100,x
    sta COLOR_RAM+$200,x
    sta COLOR_RAM+$300-$18,x
    inx
    bne clear_color_loop
    
    ; Reset cursor
    lda #0
    sta cursor_x
    sta cursor_y
    jsr update_screen_ptr
    
    rts

; Print a character to screen
; Input: A = character to print
print_char:
    cmp #$0D            ; Check for carriage return
    beq print_newline
    cmp #$08            ; Check for backspace
    beq print_backspace
    
    ; Normal character
    jsr screen_to_petscii
    
    ; Print character at current cursor position
    ldy cursor_x
    sta (screen_ptr),y
    
    ; Set color
    lda $0286           ; Current color
    sta (color_ptr),y
    
    ; Advance cursor
    inc cursor_x
    lda cursor_x
    cmp #SCREEN_WIDTH
    bne print_done
    
    ; Wrap to next line
    jsr print_newline
    
print_done:
    rts

print_newline:
    lda #0
    sta cursor_x
    inc cursor_y
    
    ; Check for screen scroll
    lda cursor_y
    cmp #SCREEN_HEIGHT
    bne newline_done
    
    jsr scroll_screen
    dec cursor_y
    
newline_done:
    jsr update_screen_ptr
    rts

print_backspace:
    lda cursor_x
    beq backspace_done  ; Already at start of line
    
    dec cursor_x
    ldy cursor_x
    lda #$20            ; Space
    sta (screen_ptr),y
    
backspace_done:
    rts

; Scroll screen up one line
scroll_screen:
    ; Copy screen data up
    ldx #0
scroll_loop:
    lda SCREEN_RAM+SCREEN_WIDTH,x
    sta SCREEN_RAM,x
    lda COLOR_RAM+SCREEN_WIDTH,x
    sta COLOR_RAM,x
    inx
    bne scroll_loop
    
    ; Continue for remaining bytes
    ldx #0
scroll_loop2:
    lda SCREEN_RAM+SCREEN_WIDTH+$100,x
    sta SCREEN_RAM+$100,x
    lda COLOR_RAM+SCREEN_WIDTH+$100,x
    sta COLOR_RAM+$100,x
    inx
    bne scroll_loop2
    
    ; Clear bottom line
    ldx #0
    lda #$20
clear_bottom:
    sta SCREEN_RAM+(SCREEN_HEIGHT-1)*SCREEN_WIDTH,x
    lda #14
    sta COLOR_RAM+(SCREEN_HEIGHT-1)*SCREEN_WIDTH,x
    inx
    cpx #SCREEN_WIDTH
    bne clear_bottom
    
    rts

; Update screen and color pointers based on cursor position
update_screen_ptr:
    ; Calculate screen address = SCREEN_RAM + (cursor_y * 40) + cursor_x
    lda cursor_y
    asl                 ; *2
    asl                 ; *4
    asl                 ; *8
    sta $96             ; Save *8
    asl                 ; *16
    asl                 ; *32
    clc
    adc $96             ; +*8 = *40
    sta $96
    
    lda #0
    rol                 ; Get high byte of multiplication
    sta $97
    
    ; Add to screen base
    lda $96
    clc
    adc #<SCREEN_RAM
    sta screen_ptr
    lda $97
    adc #>SCREEN_RAM
    sta screen_ptr+1
    
    ; Calculate color address similarly
    lda $96
    clc
    adc #<COLOR_RAM
    sta color_ptr
    lda $97
    adc #>COLOR_RAM
    sta color_ptr+1
    
    rts

; Print a null-terminated string
; Input: X,Y point to string
print_string:
    stx $96
    sty $97
    ldy #0
print_str_loop:
    lda ($96),y
    beq print_str_done
    jsr print_char
    iny
    bne print_str_loop
print_str_done:
    rts

; Print a number in decimal
; Input: A,X = 16-bit number to print
print_number:
    sta $96             ; Low byte
    stx $97             ; High byte
    
    ; Handle zero case
    ora $97
    bne print_not_zero
    lda #'0'
    jsr print_char
    rts

print_not_zero:
    ; Convert to decimal digits
    ldy #0              ; Digit counter
    
convert_loop:
    ; Divide by 10
    lda #0
    sta $98             ; Remainder
    
    ; Divide high byte
    lda $97
    jsr div_by_10
    sta $97
    lda $98
    
    ; Divide low byte
    lda $96
    jsr div_by_10
    sta $96
    
    ; Store digit
    lda $98
    clc
    adc #'0'
    pha
    iny
    
    ; Check if done
    lda $96
    ora $97
    bne convert_loop
    
    ; Print digits in reverse order
print_digits:
    pla
    jsr print_char
    dey
    bne print_digits
    
    rts

; Divide A by 10, quotient in A, remainder in $98
div_by_10:
    sta $99
    lda #0
    sta $98
    ldx #8
div_loop:
    rol $99
    rol $98
    lda $98
    cmp #10
    bcc div_skip
    sbc #10
    sta $98
    inc $99
div_skip:
    dex
    bne div_loop
    lda $99
    rts

; Convert ASCII/PETSCII for screen display
screen_to_petscii:
    ; Basic conversion - more complete version would handle all cases
    cmp #$41            ; 'A'
    bcc screen_conv_done
    cmp #$5B            ; 'Z'+1
    bcs check_lower
    sbc #$40            ; Convert to screen code
    rts

check_lower:
    cmp #$61            ; 'a'
    bcc screen_conv_done
    cmp #$7B            ; 'z'+1
    bcs screen_conv_done
    sbc #$60            ; Convert to screen code
screen_conv_done:
    rts