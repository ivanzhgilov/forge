SRC_DIR ?= .
BUILD_DIR ?= build
GUILD ?= guild
PKG_CONFIG ?= pkg-config
FORGE_BIN := $(BUILD_DIR)/bin/forge
COMPILED_DIR := $(BUILD_DIR)/lib/forge
MODULES := $(sort $(shell find "$(SRC_DIR)/forge" -type f -name '*.scm'))
OBJECTS := $(patsubst $(SRC_DIR)/%.scm,$(COMPILED_DIR)/%.go,$(MODULES))

.PHONY: build
build: $(FORGE_BIN) $(OBJECTS) $(COMPILED_DIR)/forge/VERSION

$(COMPILED_DIR)/forge/VERSION: $(SRC_DIR)/forge/VERSION
	install -Dm644 "$<" "$@"

$(FORGE_BIN): $(SRC_DIR)/main.c $(SRC_DIR)/Makefile Makefile
	@mkdir -p "$(@D)"
	$(CC) $(CPPFLAGS) $(CFLAGS) $$($(PKG_CONFIG) --cflags guile-3.0) "$<" \
		$(LDFLAGS) $$($(PKG_CONFIG) --libs guile-3.0) $(LDLIBS) -o "$@"

$(COMPILED_DIR)/%.go: $(SRC_DIR)/%.scm $(MODULES) $(SRC_DIR)/Makefile Makefile
	@mkdir -p "$(@D)"
	GUILE_AUTO_COMPILE=0 $(GUILD) compile -L "$(SRC_DIR)" -o "$@" "$<"
