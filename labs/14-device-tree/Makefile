# Makefile of lab 14-device-tree: overlay and platform driver.
#   make         build lab.dtb and labblink.ko
#   make check   test them in QEMU
obj-m := labblink.o

ifeq ($(KERNELRELEASE),)
LAB_WORK ?= $(HOME)/embedded-lab
KDIR ?= $(LAB_WORK)/build/kernel
ARCH ?= arm64
CROSS_COMPILE ?= aarch64-linux-gnu-
export ARCH CROSS_COMPILE

all:
	./build-dtb.sh
	$(MAKE) -C $(KDIR) M=$(CURDIR) modules

check: all
	QEMU_EXTRA="-dtb $(LAB_WORK)/out/dt/lab.dtb" ../common/vm-test.sh test.sh labblink.ko

deps:
	../../scripts/install-deps.sh --labs

clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) clean

.PHONY: all check deps clean
endif
