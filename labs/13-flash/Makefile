# Makefile of lab 13-flash.
#   make         build the images and the helper program
#   make check   use them in QEMU on simulated flash memories
LAB_WORK ?= $(HOME)/embedded-lab
CROSS_COMPILE ?= aarch64-linux-gnu-

all: ubitool
	./build.sh

ubitool: ubitool.c
	$(CROSS_COMPILE)gcc -O2 -Wall -Wextra -static -o $@ $<

check: all
	../common/vm-test.sh test.sh ubitool \
		$(LAB_WORK)/out/flash/rootfs.squashfs $(LAB_WORK)/out/flash/data.ubifs

deps:
	../../scripts/install-deps.sh --labs

clean:
	rm -f ubitool
	rm -rf $(LAB_WORK)/out/flash

.PHONY: all check deps clean
