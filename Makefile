# Makefile for C64 LISP Interpreter

# Default assembler (change as needed)
ASSEMBLER = acme
TARGET = c64lisp.prg
MAIN_SOURCE = main.asm

# Source files
SOURCES = main.asm memory.asm screen.asm keyboard.asm parser.asm evaluator.asm utils.asm

# Default target
all: $(TARGET)

# Build with ACME (recommended)
acme: $(TARGET)
$(TARGET): $(SOURCES)
	acme -f cbm -o $(TARGET) $(MAIN_SOURCE)

# Build with KickAssembler
kick:
	java -jar KickAss.jar $(MAIN_SOURCE) -o $(TARGET)

# Build with ca65/ld65 (cc65 toolchain)
ca65:
	ca65 -t c64 $(MAIN_SOURCE) -o main.o
	ld65 -t c64 main.o -o $(TARGET)
	rm -f main.o

# Build with VICE xa
xa:
	xa -t c64 -o $(TARGET) $(MAIN_SOURCE)

# Clean build artifacts
clean:
	rm -f $(TARGET) *.o *.lst *.sym

# Run in VICE emulator
run: $(TARGET)
	x64 $(TARGET)

# Run in headless mode for testing
test: $(TARGET)
	x64 -console -autostart $(TARGET) +warp

# Create disk image
disk: $(TARGET)
	c1541 -format "c64lisp,00" d64 c64lisp.d64
	c1541 -attach c64lisp.d64 -write $(TARGET) c64lisp

# Development targets

# Check syntax without building
syntax:
	acme -f cbm --setpc 0x0800 $(MAIN_SOURCE) -o /dev/null

# Generate listing file
listing:
	acme -f cbm -l c64lisp.lst -o $(TARGET) $(MAIN_SOURCE)

# Generate symbol table
symbols:
	acme -f cbm --symbollist -o $(TARGET) $(MAIN_SOURCE) > c64lisp.sym

# Debug build with symbols
debug:
	acme -f cbm -l c64lisp.lst --symbollist -o $(TARGET) $(MAIN_SOURCE)

# Install ACME on Ubuntu/Debian
install-acme:
	sudo apt-get update
	sudo apt-get install acme

# Install VICE emulator
install-vice:
	sudo apt-get update
	sudo apt-get install vice

# Install cc65 toolchain
install-cc65:
	sudo apt-get update
	sudo apt-get install cc65

# Quick development cycle
dev: clean syntax all run

# Package for distribution
package: $(TARGET)
	mkdir -p dist
	cp $(TARGET) dist/
	cp README.md dist/
	cp LICENSE dist/ 2>/dev/null || true
	zip -r c64lisp-$(shell date +%Y%m%d).zip dist/

# Help target
help:
	@echo "C64 LISP Interpreter Build System"
	@echo ""
	@echo "Targets:"
	@echo "  all       - Build with default assembler (ACME)"
	@echo "  acme      - Build with ACME cross-assembler"
	@echo "  kick      - Build with KickAssembler"
	@echo "  ca65      - Build with ca65/ld65 (cc65)"
	@echo "  xa        - Build with VICE xa assembler"
	@echo "  clean     - Remove build artifacts"
	@echo "  run       - Build and run in VICE"
	@echo "  test      - Run in headless mode"
	@echo "  disk      - Create C64 disk image"
	@echo "  syntax    - Check syntax only"
	@echo "  listing   - Generate assembly listing"
	@echo "  symbols   - Generate symbol table"
	@echo "  debug     - Debug build with symbols"
	@echo "  package   - Create distribution package"
	@echo "  dev       - Quick development cycle"
	@echo ""
	@echo "Installation targets:"
	@echo "  install-acme  - Install ACME assembler"
	@echo "  install-vice  - Install VICE emulator"
	@echo "  install-cc65  - Install cc65 toolchain"

# Phony targets
.PHONY: all acme kick ca65 xa clean run test disk syntax listing symbols debug install-acme install-vice install-cc65 dev package help