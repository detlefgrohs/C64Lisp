# C64 LISP Interpreter

A basic LISP interpreter for the Commodore 64 written in 6502 assembly language.

## Features

- **Maximum Memory Usage**: Disables BASIC ROM for maximum available RAM (49KB+)
- **Interactive REPL**: Read-Eval-Print Loop with keyboard input and screen output
- **Modular Design**: Split into separate assembly files for easy maintenance
- **Basic LISP Functions**: CAR, CDR, CONS, QUOTE, ATOM, arithmetic operations
- **Memory Management**: Heap allocation with basic garbage collection
- **Error Handling**: Parse and evaluation error reporting

## Memory Layout

With BASIC ROM disabled:
- `$0000-$00FF`: Zero page
- `$0100-$01FF`: Stack
- `$0200-$03FF`: OS variables and buffers
- `$0400-$07FF`: Screen memory
- `$0800-$CFFF`: LISP interpreter code and data
- `$D000-$DFFF`: I/O area (kept enabled)
- `$E000-$FFFF`: KERNAL ROM (kept enabled)

## File Structure

- `main.asm` - Main program and initialization
- `memory.asm` - Memory management and garbage collection
- `screen.asm` - Screen output and text display
- `keyboard.asm` - Keyboard input handling
- `parser.asm` - LISP expression parsing
- `evaluator.asm` - LISP expression evaluation
- `utils.asm` - Common utility functions

## Building

### Requirements

Choose one of these assemblers:
- **ACME**: Cross-assembler (recommended)
- **KickAssembler**: Advanced cross-assembler
- **ca65**: Part of cc65 toolchain
- **VICE xa**: Simple cross-assembler

### Using ACME

```bash
# Install ACME (on Ubuntu/Debian)
sudo apt-get install acme

# Assemble the program
acme -f cbm -o c64lisp.prg main.asm

# Or use the provided Makefile
make
```

### Using KickAssembler

```bash
# Download KickAssembler from http://theweb.dk/KickAssembler/
java -jar KickAss.jar main.asm -o c64lisp.prg
```

### Using ca65/ld65

```bash
# Install cc65 toolchain
sudo apt-get install cc65

# Assemble and link
ca65 -t c64 main.asm -o main.o
ld65 -t c64 main.o -o c64lisp.prg
```

## Running

### On Real Hardware
1. Transfer `c64lisp.prg` to disk or tape
2. Load and run: `LOAD "C64LISP.PRG",8,1` then `RUN`

### On Emulator (VICE)
```bash
# Start x64 emulator
x64

# In emulator, load the program
# File → Autostart disk/tape image → c64lisp.prg
```

### On Other Emulators
- **CCS64**: File → Load → c64lisp.prg → RUN
- **Hoxs64**: File → Autostart Prg → c64lisp.prg
- **Denise**: Similar load and autostart options

## Usage

After starting the interpreter, you'll see:

```
C64 LISP INTERPRETER V1.0
BASIC ROM DISABLED - MAX MEMORY
TYPE (HELP) FOR COMMANDS

> 
```

### Basic LISP Commands

```lisp
; Basic list operations
> (quote (1 2 3))
(1 2 3)

> (car (quote (1 2 3)))
1

> (cdr (quote (1 2 3)))
(2 3)

> (cons 1 (quote (2 3)))
(1 2 3)

; Arithmetic
> (+ 5 3)
8

> (* 4 7)
28

; Predicates
> (atom (quote hello))
T

> (null nil)
T

> (null (quote (1 2 3)))
NIL

; Help
> (help)
AVAILABLE FUNCTIONS:
  (CAR LIST) - FIRST ELEMENT
  (CDR LIST) - REST OF LIST
  (CONS A B) - CREATE PAIR
  (QUOTE EXPR) - LITERAL
  (ATOM EXPR) - TEST ATOM
  (NULL EXPR) - TEST NIL
  (+ A B) - ADD NUMBERS
  (- A B) - SUBTRACT
  (* A B) - MULTIPLY
  (/ A B) - DIVIDE
```

## Implementation Notes

### Memory Management
- Uses a simple mark-and-sweep garbage collector
- Heap starts at `$2000` and extends to `$C000`
- Objects are allocated sequentially with type headers

### Object Representation
- **NIL**: Null pointer (`$0000`)
- **ATOM**: Type byte + flags + pointer to string data
- **NUMBER**: Type byte + flags + 16-bit integer value
- **CONS**: Type byte + flags + CAR pointer + CDR pointer

### Parser
- Recursive descent parser for LISP expressions
- Handles parentheses, atoms, numbers, and strings
- Basic error recovery and reporting

### Keyboard Input
- Direct keyboard matrix scanning for responsiveness
- Line editing with backspace support
- Input buffer with overflow protection

### Screen Output
- Direct screen memory manipulation for speed
- Automatic scrolling when screen fills
- Support for formatted output of LISP objects

## Limitations

This is a basic implementation with several limitations:

1. **No user-defined functions** (DEFUN not implemented)
2. **Limited arithmetic** (16-bit integers only)
3. **No string manipulation** functions
4. **Simple garbage collection** (may be slow)
5. **No file I/O** operations
6. **Limited error messages**

## Extending the Interpreter

### Adding New Built-in Functions

1. Add function ID constant in `evaluator.asm`:
   ```assembly
   FUNC_NEWFUNCTION = $11
   ```

2. Add name lookup in `lookup_builtin`:
   ```assembly
   jsr compare_with_string
   !text "newfunction", 0
   bcs found_newfunction
   ```

3. Add evaluation case:
   ```assembly
   found_newfunction:
       lda #FUNC_NEWFUNCTION
       sec
       rts
   ```

4. Implement the function in the `eval_builtin` dispatcher

### Memory Layout Modifications

The memory layout can be adjusted by changing constants in `main.asm`:
- `PROGRAM_START` - Where interpreter code begins
- `SYMBOL_TABLE` - Symbol table location
- `HEAP_START` - Start of object heap
- `HEAP_END` - End of object heap

## Troubleshooting

### Assembly Errors
- Ensure all `.asm` files are in the same directory
- Check assembler syntax compatibility
- Verify zero-page variable assignments don't conflict

### Runtime Issues
- **Hangs on startup**: Check ROM disable sequence
- **Keyboard not responding**: Verify CIA initialization
- **Out of memory**: Reduce program size or increase heap

### Memory Issues
- Monitor heap usage with garbage collection
- Check for memory leaks in object creation
- Verify proper cleanup in error paths

## References

- [Commodore 64 Programmer's Reference Guide](https://www.commodore.ca/manuals/c64_programmers_reference/)
- [6502 Assembly Language Programming](http://6502.org/)
- [LISP 1.5 Programmer's Manual](http://www.softwarepreservation.org/projects/LISP/book/LISP%201.5%20Programmers%20Manual.pdf)

## License

This project is released under the MIT License. See LICENSE file for details.

## Contributing

Contributions are welcome! Areas for improvement:

1. Better error handling and messages
2. More built-in functions (MAPCAR, LAMBDA, etc.)
3. Floating-point arithmetic support
4. File I/O operations
5. Improved garbage collection
6. User-defined function support (DEFUN)
7. Macro system

Please submit pull requests with clear descriptions of changes and test cases.