# Makefile of lab 14-device-tree: overlay and platform driver.
#   make         build lab.dtb and labblink.ko
#   make check   test them in QEMU
#   make gateway compile and check the device tree of a complete board, without QEMU
#   make docker  the same in a container, then the mistakes and the binary format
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

gateway:
	./gateway/build.sh

# The same in a container, with the mistakes: no tool to install. The files are
# sent by tar, because Docker cannot mount a directory of a network file system.
# The archive of the kernel is optional: without it, the container downloads it.
docker:
	docker build -t embedded-lab-gateway gateway
	cd ../.. && tar -c labs/env.sh labs/sha256sums labs/14-device-tree \
		$$(ls cache/linux-*.tar.xz 2>/dev/null) | \
		docker run --rm -i -v gateway-work:/work embedded-lab-gateway

deps:
	../../scripts/install-deps.sh --labs

clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) clean

.PHONY: all check gateway docker deps clean
endif
