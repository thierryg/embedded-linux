# Makefile of lab 09-busybox-rootfs.
#   make             build BusyBox and the three images
#   make run         start with the initramfs
#   make run-ext4    start with an ext4 root file system on a disk
#   make run-squash  the same with SquashFS, read-only
#   make check       automatic test
LAB_WORK ?= $(HOME)/embedded-lab
IMG = $(LAB_WORK)/out/rootfs

all:
	./build.sh

run:
	../common/run-qemu.sh

run-ext4:
	../common/run-qemu.sh -d $(IMG)/rootfs.ext4 -a "rw"

run-squash:
	../common/run-qemu.sh -d $(IMG)/rootfs.squashfs -a "ro rootfstype=squashfs"

check: all
	../common/vm-test.sh test.sh

deps:
	../../scripts/install-deps.sh --labs

.PHONY: all run run-ext4 run-squash check deps
