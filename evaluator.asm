; LISP Evaluator for C64
; Handles evaluation of parsed LISP expressions

; Built-in function IDs
FUNC_QUOTE     = $01
FUNC_CAR       = $02
FUNC_CDR       = $03
FUNC_CONS      = $04
FUNC_ATOM      = $05
FUNC_EQ        = $06
FUNC_PLUS      = $07
FUNC_MINUS     = $08
FUNC_TIMES     = $09
FUNC_DIVIDE    = $0A
FUNC_LIST      = $0B
FUNC_NULL      = $0C
FUNC_DEFUN     = $0D
FUNC_COND      = $0E
FUNC_LAMBDA    = $0F
FUNC_HELP      = $10

; Evaluation stack (for recursive calls)
EVAL_STACK     = $0500
EVAL_STACK_SIZE = $100

; Zero page variables for evaluator
eval_stack_ptr = $C0    ; Evaluation stack pointer
current_expr   = $C1    ; Current expression being evaluated (2 bytes)
result_expr    = $C3    ; Result of evaluation (2 bytes)
temp_ptr1      = $C5    ; Temporary pointer 1 (2 bytes)
temp_ptr2      = $C7    ; Temporary pointer 2 (2 bytes)

init_evaluator:
    ; Initialize evaluation stack
    lda #0
    sta eval_stack_ptr
    
    ; Initialize built-in functions in symbol table
    jsr init_builtins
    
    rts

; Evaluate a LISP expression
; Input: A,X = pointer to expression to evaluate
; Output: Carry set if successful, result in A,X
;         Carry clear if evaluation error
evaluate_expression:
    sta current_expr
    stx current_expr+1
    
    ; Check for NIL
    ora current_expr+1
    beq eval_nil
    
    ; Get object type
    ldy #0
    lda (current_expr),y
    
    cmp #TYPE_NIL
    beq eval_nil
    cmp #TYPE_ATOM
    beq eval_atom
    cmp #TYPE_NUMBER
    beq eval_number
    cmp #TYPE_STRING
    beq eval_string
    cmp #TYPE_CONS
    beq eval_cons
    
    ; Unknown type
    clc
    rts

eval_nil:
    lda #0
    tax
    sec
    rts

eval_number:
eval_string:
    ; Numbers and strings evaluate to themselves
    lda current_expr
    ldx current_expr+1
    sec
    rts

eval_atom:
    ; Look up atom in symbol table
    lda current_expr
    ldx current_expr+1
    jsr lookup_symbol
    bcs eval_atom_found
    
    ; Undefined symbol error
    clc
    rts

eval_atom_found:
    ; Return the value
    sec
    rts

eval_cons:
    ; This is a function call - evaluate it
    jsr eval_function_call
    rts

; Evaluate a function call (CONS cell)
; Input: current_expr points to the CONS cell
eval_function_call:
    ; Get the function (CAR of the expression)
    ldy #2
    lda (current_expr),y    ; CAR low
    sta temp_ptr1
    iny
    lda (current_expr),y    ; CAR high
    sta temp_ptr1+1
    
    ; Check if it's an atom (function name)
    ldy #0
    lda (temp_ptr1),y
    cmp #TYPE_ATOM
    beq eval_named_function
    
    ; Could be a lambda expression or other complex function
    ; For now, return error
    clc
    rts

eval_named_function:
    ; Get function name and look up built-in
    lda temp_ptr1
    ldx temp_ptr1+1
    jsr lookup_builtin
    bcs eval_builtin
    
    ; Not a built-in, look up user-defined function
    jsr lookup_user_function
    bcs eval_user_function
    
    ; Unknown function
    clc
    rts

eval_builtin:
    ; A = built-in function ID
    ; Get arguments (CDR of expression)
    ldy #4
    lda (current_expr),y    ; CDR low
    sta temp_ptr2
    iny
    lda (current_expr),y    ; CDR high
    sta temp_ptr2+1
    
    ; Call the appropriate built-in function
    cmp #FUNC_QUOTE
    beq builtin_quote
    cmp #FUNC_CAR
    beq builtin_car
    cmp #FUNC_CDR
    beq builtin_cdr
    cmp #FUNC_CONS
    beq builtin_cons
    cmp #FUNC_ATOM
    beq builtin_atom
    cmp #FUNC_EQ
    beq builtin_eq
    cmp #FUNC_PLUS
    beq builtin_plus
    cmp #FUNC_MINUS
    beq builtin_minus
    cmp #FUNC_TIMES
    beq builtin_times
    cmp #FUNC_DIVIDE
    beq builtin_divide
    cmp #FUNC_LIST
    beq builtin_list
    cmp #FUNC_NULL
    beq builtin_null
    cmp #FUNC_HELP
    beq builtin_help
    
    ; Unknown built-in
    clc
    rts

eval_user_function:
    ; Evaluate user-defined function
    ; (Not implemented in this basic version)
    clc
    rts

; Built-in function implementations

builtin_quote:
    ; (quote expr) - return expr without evaluating
    lda temp_ptr2       ; Arguments
    ldx temp_ptr2+1
    ora temp_ptr2+1
    beq quote_error     ; No arguments
    
    ; Get first argument
    jsr get_car
    sec
    rts

quote_error:
    clc
    rts

builtin_car:
    ; (car list) - return first element of list
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr eval_args_one   ; Evaluate single argument
    bcc car_error
    
    ; Check if result is a CONS cell
    ldy #0
    lda (result_expr),y
    cmp #TYPE_CONS
    bne car_error
    
    ; Return CAR
    lda result_expr
    ldx result_expr+1
    jsr get_car
    sec
    rts

car_error:
    clc
    rts

builtin_cdr:
    ; (cdr list) - return rest of list
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr eval_args_one
    bcc cdr_error
    
    ; Check if result is a CONS cell
    ldy #0
    lda (result_expr),y
    cmp #TYPE_CONS
    bne cdr_error
    
    ; Return CDR
    lda result_expr
    ldx result_expr+1
    jsr get_cdr
    sec
    rts

cdr_error:
    clc
    rts

builtin_cons:
    ; (cons a b) - create new CONS cell
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr eval_args_two   ; Evaluate two arguments
    bcc cons_error
    
    ; Create CONS cell with the two arguments
    ; Arguments are in temp_ptr1 and temp_ptr2
    lda temp_ptr1
    ldx temp_ptr1+1
    ldy temp_ptr2
    lda temp_ptr2+1
    sta $90
    jsr create_cons
    
    rts

cons_error:
    clc
    rts

builtin_atom:
    ; (atom expr) - test if expr is an atom
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr eval_args_one
    bcc atom_error
    
    ; Check if result is an atom
    ldy #0
    lda (result_expr),y
    cmp #TYPE_ATOM
    beq atom_true
    
    ; Return NIL (false)
    lda #0
    tax
    sec
    rts

atom_true:
    ; Return T (true) - create atom "T"
    jsr create_true_atom
    sec
    rts

atom_error:
    clc
    rts

builtin_eq:
    ; (eq a b) - test equality
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr eval_args_two
    bcc eq_error
    
    ; Compare the two values
    jsr compare_objects
    bcs eq_true
    
    ; Return NIL
    lda #0
    tax
    sec
    rts

eq_true:
    jsr create_true_atom
    sec
    rts

eq_error:
    clc
    rts

builtin_plus:
    ; (+ a b) - addition
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr eval_args_two
    bcc plus_error
    
    ; Add the numbers
    jsr add_numbers
    rts

plus_error:
    clc
    rts

builtin_minus:
    ; (- a b) - subtraction
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr eval_args_two
    bcc minus_error
    
    ; Subtract the numbers
    jsr subtract_numbers
    rts

minus_error:
    clc
    rts

builtin_times:
    ; (* a b) - multiplication
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr eval_args_two
    bcc times_error
    
    ; Multiply the numbers
    jsr multiply_numbers
    rts

times_error:
    clc
    rts

builtin_divide:
    ; (/ a b) - division
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr eval_args_two
    bcc divide_error
    
    ; Divide the numbers
    jsr divide_numbers
    rts

divide_error:
    clc
    rts

builtin_list:
    ; (list a b c...) - create list from arguments
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr eval_all_args
    ; Return the list of evaluated arguments
    rts

builtin_null:
    ; (null expr) - test if expr is NIL
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr eval_args_one
    bcc null_error
    
    ; Check if result is NIL
    lda result_expr
    ora result_expr+1
    beq null_true
    
    ; Check for NIL type
    ldy #0
    lda (result_expr),y
    cmp #TYPE_NIL
    beq null_true
    
    ; Return NIL (false)
    lda #0
    tax
    sec
    rts

null_true:
    jsr create_true_atom
    sec
    rts

null_error:
    clc
    rts

builtin_help:
    ; (help) - show help information
    jsr show_help_text
    lda #0              ; Return NIL
    tax
    sec
    rts

; Helper functions for evaluation

; Evaluate one argument
; Input: A,X = argument list
; Output: result in result_expr
eval_args_one:
    ; Check for empty list
    sta temp_ptr1
    stx temp_ptr1+1
    ora temp_ptr1+1
    beq eval_one_error
    
    ; Get first argument and evaluate it
    jsr get_car
    jsr evaluate_expression
    bcc eval_one_error
    
    sta result_expr
    stx result_expr+1
    sec
    rts

eval_one_error:
    clc
    rts

; Evaluate two arguments
; Input: A,X = argument list
; Output: results in temp_ptr1 and temp_ptr2
eval_args_two:
    ; Get and evaluate first argument
    jsr eval_args_one
    bcc eval_two_error
    
    lda result_expr
    sta temp_ptr1
    lda result_expr+1
    sta temp_ptr1+1
    
    ; Get second argument
    lda temp_ptr2
    ldx temp_ptr2+1
    jsr get_cdr
    jsr eval_args_one
    bcc eval_two_error
    
    lda result_expr
    sta temp_ptr2
    lda result_expr+1
    sta temp_ptr2+1
    
    sec
    rts

eval_two_error:
    clc
    rts

; Evaluate all arguments in a list
eval_all_args:
    ; For simplicity, just return the original list
    ; A full implementation would evaluate each argument
    lda temp_ptr2
    ldx temp_ptr2+1
    sec
    rts

; Get CAR of a CONS cell
; Input: A,X = CONS cell
; Output: A,X = CAR
get_car:
    sta temp_ptr1
    stx temp_ptr1+1
    ldy #2
    lda (temp_ptr1),y
    tax
    iny
    lda (temp_ptr1),y
    rts

; Get CDR of a CONS cell
; Input: A,X = CONS cell
; Output: A,X = CDR
get_cdr:
    sta temp_ptr1
    stx temp_ptr1+1
    ldy #4
    lda (temp_ptr1),y
    tax
    iny
    lda (temp_ptr1),y
    rts

; Initialize built-in function names in symbol table
init_builtins:
    ; This would set up the symbol table with built-in function names
    ; For simplicity, we'll handle this in lookup_builtin
    rts

; Look up built-in function by name
; Input: A,X = atom pointer
; Output: Carry set if found, A = function ID
lookup_builtin:
    ; Compare atom with built-in names
    ; This is a simplified implementation
    jsr compare_with_string
    !text "quote", 0
    bcs found_quote
    
    jsr compare_with_string
    !text "car", 0
    bcs found_car
    
    jsr compare_with_string
    !text "cdr", 0
    bcs found_cdr
    
    ; Add more built-ins...
    
    clc                 ; Not found
    rts

found_quote:
    lda #FUNC_QUOTE
    sec
    rts

found_car:
    lda #FUNC_CAR
    sec
    rts

found_cdr:
    lda #FUNC_CDR
    sec
    rts

; Look up user-defined function
lookup_user_function:
    ; Not implemented in this basic version
    clc
    rts

; Look up symbol in symbol table
lookup_symbol:
    ; Not fully implemented - return NIL for now
    lda #0
    tax
    clc
    rts

; Create "T" atom for true values
create_true_atom:
    ; Create an atom with value "T"
    ldx #<true_string
    ldy #>true_string
    jsr create_atom
    rts

true_string:
    !text "T", 0

; Compare objects for equality
compare_objects:
    ; Simplified comparison - just compare pointers
    lda temp_ptr1
    cmp temp_ptr2
    bne not_equal
    lda temp_ptr1+1
    cmp temp_ptr2+1
    bne not_equal
    sec
    rts
not_equal:
    clc
    rts

; Arithmetic operations (simplified)
add_numbers:
subtract_numbers:
multiply_numbers:
divide_numbers:
    ; These would implement actual arithmetic
    ; For now, just return 0
    lda #0
    tax
    jsr create_number
    rts

; Compare atom with string
compare_with_string:
    ; This would compare the atom name with a string
    ; For now, always return false
    clc
    rts

; Show help text
show_help_text:
    ldx #0
help_loop:
    lda help_message,x
    beq help_done
    jsr print_char
    inx
    bne help_loop
help_done:
    rts

help_message:
    !text "AVAILABLE FUNCTIONS:", $0D
    !text "  (CAR LIST) - FIRST ELEMENT", $0D
    !text "  (CDR LIST) - REST OF LIST", $0D
    !text "  (CONS A B) - CREATE PAIR", $0D
    !text "  (QUOTE EXPR) - LITERAL", $0D
    !text "  (ATOM EXPR) - TEST ATOM", $0D
    !text "  (NULL EXPR) - TEST NIL", $0D
    !text "  (+ A B) - ADD NUMBERS", $0D
    !text "  (- A B) - SUBTRACT", $0D
    !text "  (* A B) - MULTIPLY", $0D
    !text "  (/ A B) - DIVIDE", $0D, $00

; Print evaluation result
print_result:
    ; Print the result expression
    lda result_expr
    ldx result_expr+1
    jsr print_lisp_object
    
    ; Print newline
    lda #$0D
    jsr print_char
    rts

; Print a LISP object
print_lisp_object:
    ; Check for NIL
    ora result_expr+1
    beq print_nil
    
    ; Get object type
    sta temp_ptr1
    stx temp_ptr1+1
    ldy #0
    lda (temp_ptr1),y
    
    cmp #TYPE_NIL
    beq print_nil
    cmp #TYPE_ATOM
    beq print_atom_obj
    cmp #TYPE_NUMBER
    beq print_number_obj
    cmp #TYPE_STRING
    beq print_string_obj
    cmp #TYPE_CONS
    beq print_cons_obj
    
    ; Unknown type
    ldx #0
-   lda unknown_msg,x
    beq +
    jsr print_char
    inx
    bne -
+   rts

print_nil:
    ldx #0
-   lda nil_msg,x
    beq +
    jsr print_char
    inx
    bne -
+   rts

print_atom_obj:
    ; Print atom name
    ; (Simplified - would extract actual string)
    ldx #0
-   lda atom_msg,x
    beq +
    jsr print_char
    inx
    bne -
+   rts

print_number_obj:
    ; Print number value
    ldy #2
    lda (temp_ptr1),y   ; Get number low
    tax
    iny
    lda (temp_ptr1),y   ; Get number high
    jsr print_number
    rts

print_string_obj:
    ; Print string value
    ldx #0
-   lda string_msg,x
    beq +
    jsr print_char
    inx
    bne -
+   rts

print_cons_obj:
    ; Print list
    lda #'('
    jsr print_char
    ; (Simplified - would recursively print elements)
    lda #')'
    jsr print_char
    rts

nil_msg:     !text "NIL", 0
atom_msg:    !text "ATOM", 0
string_msg:  !text "STRING", 0
unknown_msg: !text "UNKNOWN", 0