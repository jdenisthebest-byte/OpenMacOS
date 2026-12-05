CC ?= cc
AR ?= ar
SWIFTC ?= swiftc
CFLAGS ?= -O2 -std=c11 -Wall -Wextra -Werror
BUILD_DIR ?= build

.PHONY: all test test-swift clean
all: $(BUILD_DIR)/libPDAppIntents.a $(BUILD_DIR)/local_intents_probe

$(BUILD_DIR):
	mkdir -p $@

$(BUILD_DIR)/PDAppIntents.o: src/PDAppIntents.c include/PDAppIntents.h | $(BUILD_DIR)
	$(CC) $(CPPFLAGS) $(CFLAGS) -Iinclude -c $< -o $@

$(BUILD_DIR)/libPDAppIntents.a: $(BUILD_DIR)/PDAppIntents.o
	$(AR) rcs $@ $<

$(BUILD_DIR)/local_intents_probe: tests/local_intents_probe.c $(BUILD_DIR)/libPDAppIntents.a
	$(CC) $(CPPFLAGS) $(CFLAGS) -Iinclude $^ $(LDFLAGS) $(LDLIBS) -o $@

test: all
	"$(BUILD_DIR)/local_intents_probe"

test-swift: $(BUILD_DIR)/libPDAppIntents.a
	$(SWIFTC) -swift-version 6 -warnings-as-errors -module-cache-path "$(BUILD_DIR)/swift-module-cache" \
	  -I include tests/local_intents_interop.swift -L "$(BUILD_DIR)" -lPDAppIntents -o "$(BUILD_DIR)/swift_interop"
	"$(BUILD_DIR)/swift_interop"

clean:
	rm -rf -- "$(BUILD_DIR)"
