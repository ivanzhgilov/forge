ASM ?= nasm
ASMFLAGS ?= -f elf64 -Iinclude/ -Idata/
OBJECTS := build/main.o build/dict.o build/lib.o

.PHONY: all clean
all: build/dictionary

build/dictionary: $(OBJECTS)
	$(LD) $(LDFLAGS) -m elf_x86_64 -o $@ $^

build/%.o: src/%.asm Makefile | build
	$(ASM) $(ASMFLAGS) -o $@ $<

build/main.o: include/lib.inc include/dict.inc include/colon.inc data/words.inc
build/dict.o: include/lib.inc include/colon.inc

build:
	mkdir -p $@

clean:
	rm -rf -- build
