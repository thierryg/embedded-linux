# lab.mk - rules shared by the C labs. A lab Makefile sets PROGS (and
# optionally LDLIBS), then includes this file.
#
#   make                                       build for this machine
#   make CROSS_COMPILE=aarch64-linux-gnu-      build for a 64-bit Arm board
#   make check                                 build and test
#   make check-arm                             build for Arm, test in QEMU
#   make deps                                  install the packages of all labs
CROSS_COMPILE ?=
CC      := $(CROSS_COMPILE)gcc
CFLAGS  ?= -O2 -g
CFLAGS  += -std=gnu11 -Wall -Wextra
LDLIBS  += -pthread
# One output directory per architecture: objects are never mixed.
BUILD   := build/$(or $(patsubst %-,%,$(CROSS_COMPILE)),native)
BINS    := $(addprefix $(BUILD)/,$(PROGS))
COMMON  := $(dir $(lastword $(MAKEFILE_LIST)))

all: $(BINS)

$(BUILD)/%: %.c
	@mkdir -p $(BUILD)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $< $(LDLIBS)

check: all
	BUILD=$(BUILD) RUN="$(RUN)" sh ./test.sh

check-arm:
	$(MAKE) check CROSS_COMPILE=aarch64-linux-gnu- \
		RUN="qemu-aarch64 -L /usr/aarch64-linux-gnu"

deps:
	$(COMMON)../../scripts/install-deps.sh --labs

clean:
	rm -rf build

.PHONY: all check check-arm deps clean
