; C64 LISP Interpreter - Main Program
; Assembled with ACME, KickAssembler, or ca65
;
; Memory layout with BASIC ROM disabled:
; $0000-$00FF: Zero page
; $0100-$01FF: Stack
; $0200-$03FF: OS variables and buffers
; $0400-$07FF: Screen memory
; $0800-$CFFF: LISP interpreter (our code)
; $D000-$DFFF: I/O area
; $E000-$FFFF: KERNAL ROM (kept enabled)

!cpu 6502

; Memory locations
BASIC_ROM_CTRL = $01
SCREEN_RAM     = $0400
COLOR_RAM      = $D800
CIA1_PRA       = $DC00
CIA1_PRB       = $DC01

; LISP interpreter memory areas
PROGRAM_START  = $0800
SYMBOL_TABLE   = $1000
HEAP_START     = $2000
HEAP_END       = $C000

*= PROGRAM_START

; Include all modules
!source "memory.asm"
!source "screen.asm"
!source "keyboard.asm"
!source "parser.asm"
!source "evaluator.asm"
!source "utils.asm"

main:
    ; Disable BASIC ROM to get more memory
    lda #$36        ; Disable BASIC ROM, keep KERNAL and I/O
    sta BASIC_ROM_CTRL
    
    ; Initialize all subsystems
    jsr init_memory
    jsr init_screen
    jsr init_keyboard
    jsr init_parser
    jsr init_evaluator
    
    ; Clear screen and display welcome message
    jsr clear_screen
    jsr show_welcome
    
    ; Main REPL (Read-Eval-Print Loop)
main_loop:
    ; Show prompt
    jsr show_prompt
    
    ; Read expression from keyboard
    jsr read_expression
    bcc parse_error     ; If carry clear, input error
    
    ; Parse the expression
    jsr parse_expression
    bcc parse_error     ; If carry clear, parse error
    
    ; Evaluate the expression
    jsr evaluate_expression
    bcc eval_error      ; If carry clear, evaluation error
    
    ; Print the result
    jsr print_result
    
    ; Continue loop
    jmp main_loop

parse_error:
    jsr print_parse_error
    jmp main_loop

eval_error:
    jsr print_eval_error
    jmp main_loop

; Display welcome message
show_welcome:
    ldx #0
welcome_loop:
    lda welcome_msg,x
    beq welcome_done
    jsr print_char
    inx
    bne welcome_loop
welcome_done:
    rts

; Display prompt
show_prompt:
    ldx #0
prompt_loop:
    lda prompt_msg,x
    beq prompt_done
    jsr print_char
    inx
    bne prompt_loop
prompt_done:
    rts

; Error message handlers
print_parse_error:
    ldx #0
-   lda parse_err_msg,x
    beq +
    jsr print_char
    inx
    bne -
+   rts

print_eval_error:
    ldx #0
-   lda eval_err_msg,x
    beq +
    jsr print_char
    inx
    bne -
+   rts

; Messages
welcome_msg:
    !text "C64 LISP INTERPRETER V1.0", $0D
    !text "BASIC ROM DISABLED - MAX MEMORY", $0D
    !text "TYPE (HELP) FOR COMMANDS", $0D, $0D, $00

prompt_msg:
    !text "> ", $00

parse_err_msg:
    !text "PARSE ERROR", $0D, $00

eval_err_msg:
    !text "EVAL ERROR", $0D, $00