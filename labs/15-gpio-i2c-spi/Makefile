# Makefile of lab 15-gpio-i2c-spi: buses and GPIO lines from user space.
#   make         build the programs and the device tree
#   make check   test them in QEMU with simulated devices
LAB_WORK ?= $(HOME)/embedded-lab
CROSS_COMPILE ?= aarch64-linux-gnu-
PROGS = i2ctemp spixfer gpiowatch

all: $(PROGS) spi.dtb

%: %.c
	$(CROSS_COMPILE)gcc -O2 -Wall -Wextra -static -o $@ $<

spi.dtb: spi-overlay.dts
	../14-device-tree/build-dtb.sh >/dev/null
	dtc -@ -I dts -O dtb -o spi-overlay.dtbo $<
	fdtoverlay -i $(LAB_WORK)/out/dt/virt.dtb -o $@ spi-overlay.dtbo

check: all
	QEMU_EXTRA="-dtb $(CURDIR)/spi.dtb" ../common/vm-test.sh test.sh $(PROGS)

deps:
	../../scripts/install-deps.sh --labs

clean:
	rm -f $(PROGS) *.dtb *.dtbo

.PHONY: all check deps clean
