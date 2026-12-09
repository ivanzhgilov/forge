.DEFAULT_GOAL := help
GUILE_CACHE_ROOT ?= $(HOME)/.cache/guile/ccache

GUILE ?= guile
SRC_DIR ?= src
MAIN ?= $(SRC_DIR)/main.scm
GUILE_FLAGS ?= -L $(SRC_DIR) -L .

BUILD_DIR ?= build
PREFIX ?= /usr/local
include $(SRC_DIR)/Makefile

TEST_RUNNER ?= tests/run.scm
TEST_LOG ?= logs/test.log

INITRAMFS_KERNEL ?=
INITRAMFS_BUSYBOX ?=
INITRAMFS_PACKAGE ?= initramfs
INITRAMFS_QEMU_TIMEOUT ?= 60

.PHONY: build install dist run run-qemu help version test test-dist test-initramfs-qemu clean clean-all clean-guile-cache

install: build
	@set -e; for module in $(OBJECTS:$(COMPILED_DIR)/%=%); do \
		install -Dm644 "$(COMPILED_DIR)/$$module" "$(DESTDIR)$(PREFIX)/lib/forge/$$module"; \
	done
	install -Dm644 "$(COMPILED_DIR)/forge/VERSION" "$(DESTDIR)$(PREFIX)/lib/forge/forge/VERSION"
	install -Dm755 "$(FORGE_BIN)" "$(DESTDIR)$(PREFIX)/bin/forge"
	install -Dm644 completions/forge "$(DESTDIR)$(PREFIX)/share/bash-completion/completions/forge"

dist: build
	+sh scripts/dist.sh "$(MAKE)"

run:
	$(GUILE) $(GUILE_FLAGS) $(MAIN) $(ARGS)

help:
	$(GUILE) $(GUILE_FLAGS) $(MAIN) --help

version:
	$(GUILE) $(GUILE_FLAGS) $(MAIN) --version

test:
	@mkdir -p "$(dir $(TEST_LOG))"
	$(GUILE) $(GUILE_FLAGS) $(TEST_RUNNER) "$(TEST_LOG)"

test-dist: dist
	sh tests/smoke/dist.sh

run-qemu test-initramfs-qemu: export INITRAMFS_KERNEL := $(INITRAMFS_KERNEL)
run-qemu test-initramfs-qemu: export INITRAMFS_BUSYBOX := $(INITRAMFS_BUSYBOX)
run-qemu test-initramfs-qemu: export INITRAMFS_PACKAGE := $(INITRAMFS_PACKAGE)
run-qemu:
	sh scripts/run-qemu.sh $(GUILE) $(GUILE_FLAGS) $(MAIN)

test-initramfs-qemu: export INITRAMFS_QEMU_TIMEOUT := $(INITRAMFS_QEMU_TIMEOUT)
test-initramfs-qemu:
	sh tests/smoke/initramfs-qemu.sh $(GUILE) $(GUILE_FLAGS) $(MAIN)

clean:
	rm -rf -- build logs dist

clean-all: clean
	rm -rf -- profiles store

clean-guile-cache:
	@for cache in "$(GUILE_CACHE_ROOT)"/*; do \
		[ -d "$$cache" ] || continue; \
		rm -rf "$$cache$(CURDIR)"; \
	done


