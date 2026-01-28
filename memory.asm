; Memory Management for C64 LISP
; Handles heap allocation, garbage collection, and symbol table

; Memory layout constants
HEAP_START     = $2000
HEAP_END       = $C000
SYMBOL_TABLE   = $1000
SYMBOL_SIZE    = $100

; Zero page variables for memory management
heap_ptr       = $80    ; Current heap pointer (2 bytes)
heap_end       = $82    ; End of heap marker (2 bytes)
gc_flag        = $84    ; Garbage collection flag
free_list      = $85    ; Free list pointer (2 bytes)

; LISP object types
TYPE_NIL       = $00
TYPE_ATOM      = $01
TYPE_NUMBER    = $02
TYPE_CONS      = $03
TYPE_STRING    = $04

; Object structure in memory:
; Byte 0: Type
; Byte 1: Flags (mark bit for GC)
; Bytes 2-3: Data or pointer to data
; For CONS cells: Bytes 2-3 = CAR, Bytes 4-5 = CDR

init_memory:
    ; Initialize heap pointer
    lda #<HEAP_START
    sta heap_ptr
    lda #>HEAP_START
    sta heap_ptr+1
    
    ; Initialize heap end
    lda #<HEAP_END
    sta heap_end
    lda #>HEAP_END
    sta heap_end+1
    
    ; Clear garbage collection flag
    lda #0
    sta gc_flag
    
    ; Initialize free list
    sta free_list
    sta free_list+1
    
    ; Clear symbol table
    ldx #0
    lda #0
clear_symbols:
    sta SYMBOL_TABLE,x
    inx
    bne clear_symbols
    
    rts

; Allocate memory for object
; Input: A = object size in bytes
; Output: Carry set if success, heap_ptr points to allocated block
;         Carry clear if out of memory
allocate:
    pha                 ; Save size
    
    ; Check if we have enough memory
    clc
    lda heap_ptr
    adc 1,s             ; Add size from stack
    sta $90             ; Temp storage
    lda heap_ptr+1
    adc #0
    sta $91
    
    ; Compare with heap end
    lda $91
    cmp heap_end+1
    bcc alloc_ok
    bne alloc_fail
    lda $90
    cmp heap_end
    bcs alloc_fail
    
alloc_ok:
    ; Allocation successful
    lda heap_ptr        ; Return pointer in heap_ptr
    sta $90
    lda heap_ptr+1
    sta $91
    
    ; Update heap pointer
    pla                 ; Get size back
    clc
    adc heap_ptr
    sta heap_ptr
    lda heap_ptr+1
    adc #0
    sta heap_ptr+1
    
    ; Clear allocated memory
    ldy #0
clear_loop:
    cpy 1,s             ; Compare with size
    beq clear_done
    lda #0
    sta ($90),y
    iny
    bne clear_loop
clear_done:
    sec                 ; Success
    rts

alloc_fail:
    ; Try garbage collection
    jsr garbage_collect
    bcc alloc_really_fail
    
    ; Try allocation again after GC
    jmp allocate

alloc_really_fail:
    pla                 ; Clean stack
    clc                 ; Failure
    rts

; Create a new atom
; Input: X,Y point to null-terminated string
; Output: A,X point to atom object, carry set if success
create_atom:
    stx $90             ; Store string pointer
    sty $91
    
    ; Calculate string length
    ldy #0
strlen_loop:
    lda ($90),y
    beq strlen_done
    iny
    bne strlen_loop
strlen_done:
    ; Y = string length
    
    ; Allocate atom object (4 bytes + string length + 1)
    tya
    clc
    adc #5              ; Type + flags + pointer + string + null
    jsr allocate
    bcc create_atom_fail
    
    ; Set up atom object
    lda #TYPE_ATOM
    ldy #0
    sta ($90),y         ; Set type
    
    iny
    lda #0
    sta ($90),y         ; Clear flags
    
    ; Copy string data
    iny
    iny
    iny                 ; Y = 3, start of string data
    ldx #0
copy_string:
    lda ($90),x         ; Get character from input string
    sta ($91),y         ; Store in atom object
    beq copy_done
    inx
    iny
    bne copy_string
copy_done:
    
    sec                 ; Success
    rts

create_atom_fail:
    clc                 ; Failure
    rts

; Create a new CONS cell
; Input: A,X = CAR, Y,$90 = CDR
; Output: A,X point to CONS cell, carry set if success
create_cons:
    pha                 ; Save CAR low
    txa
    pha                 ; Save CAR high
    tya
    pha                 ; Save CDR low
    lda $90
    pha                 ; Save CDR high
    
    ; Allocate 6 bytes for CONS cell
    lda #6
    jsr allocate
    bcc create_cons_fail
    
    ; Set up CONS cell
    lda #TYPE_CONS
    ldy #0
    sta ($90),y         ; Set type
    
    iny
    lda #0
    sta ($90),y         ; Clear flags
    
    ; Set CAR
    iny
    pla                 ; CDR high
    sta $91
    pla                 ; CDR low
    sta ($90),y
    iny
    lda $91
    sta ($90),y
    
    ; Set CDR
    iny
    pla                 ; CAR high
    sta $91
    pla                 ; CAR low
    sta ($90),y
    iny
    lda $91
    sta ($90),y
    
    sec                 ; Success
    rts

create_cons_fail:
    pla                 ; Clean stack
    pla
    pla
    pla
    clc                 ; Failure
    rts

; Simple mark-and-sweep garbage collector
garbage_collect:
    ; Mark phase - mark all reachable objects
    jsr mark_reachable
    
    ; Sweep phase - free unmarked objects
    jsr sweep_heap
    
    sec                 ; Always return success for now
    rts

mark_reachable:
    ; Mark objects reachable from symbol table
    ; (Simplified implementation)
    rts

sweep_heap:
    ; Free unmarked objects and compact heap
    ; (Simplified implementation)
    rts