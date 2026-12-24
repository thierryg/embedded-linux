# Makefile of lab 06-kernel-module: two modules and a test program.
#
#   make                 for the kernel of lab 08 (64-bit Arm, cross-compiled)
#   make KDIR=/lib/modules/$(uname -r)/build ARCH=x86_64 CROSS_COMPILE=
#                        for the running kernel
#   make check           load the modules in QEMU and test them
#
# This file is read twice: by make, then by the kernel build system, which only
# looks at obj-m.
obj-m := hello.o labdev.o

ifeq ($(KERNELRELEASE),)
LAB_WORK ?= $(HOME)/embedded-lab
KDIR ?= $(LAB_WORK)/build/kernel
ARCH ?= arm64
CROSS_COMPILE ?= aarch64-linux-gnu-
export ARCH CROSS_COMPILE

all: modules labtest

modules:
	$(MAKE) -C $(KDIR) M=$(CURDIR) modules

labtest: labtest.c labdev.h
	$(CROSS_COMPILE)gcc -O2 -Wall -Wextra -static -o $@ $<

check: all
	../common/vm-test.sh test.sh hello.ko labdev.ko labtest

deps:
	../../scripts/install-deps.sh --labs

clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) clean
	rm -f labtest

.PHONY: all modules check deps clean
endif
