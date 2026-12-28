# Makefile - build and test the labs.
#
#   make env          build the Docker image of the labs (optional)
#   make check-user   labs 01 to 05: native, then arm64 programs in QEMU
#   make check-host   labs 21 and 22: on the PC, without the board
#   make board        kernel, root file system, U-Boot (labs 08, 09, 10)
#   make check-board  labs 06, 09, 10, 13, 14, 15, 17 in the virtual machine
#   make deps         install the packages (Debian, Ubuntu, Mint, Fedora, RHEL, Gentoo)
#   make clean        remove the products built inside the lab directories
# Labs 00, 07, 11, 12, 16, 18, 19 and 20 are longer or need root: see their README.md.
USER_LABS  = 01-processes 02-threads 03-signals 04-pipes 05-sysv-ipc
HOST_LABS  = 21-security 22-integration
BOARD_LABS = 06-kernel-module 09-busybox-rootfs 10-u-boot 13-flash \
             14-device-tree 15-gpio-i2c-spi 17-realtime
CLEAN_LABS = $(USER_LABS) $(HOST_LABS) 06-kernel-module 13-flash 14-device-tree 15-gpio-i2c-spi 17-realtime

all: check-user

env:
	docker build -t embedded-lab .

check-user:
	set -e; for d in $(USER_LABS); do $(MAKE) -C $$d check check-arm; done

check-host:
	set -e; for d in $(HOST_LABS); do $(MAKE) -C $$d check; done

board:
	08-kernel/build.sh
	08-kernel/build.sh rt
	09-busybox-rootfs/build.sh
	10-u-boot/build.sh

check-board:
	set -e; for d in $(BOARD_LABS); do $(MAKE) -C $$d check; done

deps:
	../scripts/install-deps.sh --labs

clean:
	-for d in $(CLEAN_LABS); do $(MAKE) -C $$d clean; done

.PHONY: all env check-user check-host board check-board deps clean
