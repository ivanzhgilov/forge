.DEFAULT_GOAL := help
GUILE_CACHE_ROOT ?= $(HOME)/.cache/guile/ccache

GUILE ?= guile
GUILD ?= guild
PKG_CONFIG ?= pkg-config
SRC_DIR ?= src
MAIN ?= $(SRC_DIR)/main.scm
GUILE_FLAGS ?= -L $(SRC_DIR) -L .

BUILD_DIR ?= build
PREFIX ?= /usr/local
FORGE_BIN := $(BUILD_DIR)/bin/forge
COMPILED_DIR := $(BUILD_DIR)/lib/forge
MODULES := $(sort $(shell find "$(SRC_DIR)/forge" -type f -name '*.scm'))
OBJECTS := $(patsubst $(SRC_DIR)/%.scm,$(COMPILED_DIR)/%.go,$(MODULES))

TEST_RUNNER ?= tests/run.scm
TEST_LOG ?= logs/test.log

INITRAMFS_KERNEL ?=
INITRAMFS_BUSYBOX ?=
# One profile path per line, as printed by forge profile.
INITRAMFS_PROFILES ?=
INITRAMFS_QEMU_TIMEOUT ?= 60

.PHONY: build install run run-qemu help version test test-initramfs-qemu clean clean-all clean-guile-cache

build: $(FORGE_BIN) $(OBJECTS)

install: build
	@set -e; for module in $(OBJECTS:$(COMPILED_DIR)/%=%); do \
		install -Dm644 "$(COMPILED_DIR)/$$module" "$(DESTDIR)$(PREFIX)/lib/forge/$$module"; \
	done
	install -Dm755 "$(FORGE_BIN)" "$(DESTDIR)$(PREFIX)/bin/forge"
	install -Dm644 completions/forge "$(DESTDIR)$(PREFIX)/share/bash-completion/completions/forge"

$(FORGE_BIN): $(SRC_DIR)/main.c Makefile
	@mkdir -p "$(@D)"
	$(CC) $(CPPFLAGS) $(CFLAGS) $$($(PKG_CONFIG) --cflags guile-3.0) "$<" \
		$(LDFLAGS) $$($(PKG_CONFIG) --libs guile-3.0) $(LDLIBS) -o "$@"

$(COMPILED_DIR)/%.go: $(SRC_DIR)/%.scm $(MODULES) Makefile
	@mkdir -p "$(@D)"
	GUILE_AUTO_COMPILE=0 $(GUILD) compile -L "$(SRC_DIR)" -o "$@" "$<"

run:
	$(GUILE) $(GUILE_FLAGS) $(MAIN) $(ARGS)

help:
	$(GUILE) $(GUILE_FLAGS) $(MAIN) --help

version:
	$(GUILE) $(GUILE_FLAGS) $(MAIN) --version

test:
	@mkdir -p "$(dir $(TEST_LOG))"
	$(GUILE) $(GUILE_FLAGS) $(TEST_RUNNER) "$(TEST_LOG)"

run-qemu test-initramfs-qemu: export INITRAMFS_KERNEL := $(INITRAMFS_KERNEL)
run-qemu test-initramfs-qemu: export INITRAMFS_BUSYBOX := $(INITRAMFS_BUSYBOX)
run-qemu test-initramfs-qemu: export INITRAMFS_PROFILES := $(value INITRAMFS_PROFILES)
run-qemu:
	sh scripts/run-qemu.sh $(GUILE) $(GUILE_FLAGS) $(MAIN)

test-initramfs-qemu: export INITRAMFS_QEMU_TIMEOUT := $(INITRAMFS_QEMU_TIMEOUT)
test-initramfs-qemu:
	sh tests/smoke/initramfs-qemu.sh $(GUILE) $(GUILE_FLAGS) $(MAIN)

clean:
	rm -rf -- build logs .forge-initramfs-??????
	rm -f -- *.cpio *.cpio.gz

clean-all: clean
	rm -rf -- profiles store

clean-guile-cache:
	@for cache in "$(GUILE_CACHE_ROOT)"/*; do \
		[ -d "$$cache" ] || continue; \
		rm -rf "$$cache$(CURDIR)"; \
	done


