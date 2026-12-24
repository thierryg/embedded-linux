# Makefile of lab 08-kernel.
#   make         configure and build the kernel
#   make rt      the same with PREEMPT_RT
#   make run     start it with the initramfs of lab 09
all:
	./build.sh

rt:
	./build.sh rt

run:
	../common/run-qemu.sh

deps:
	../../scripts/install-deps.sh --labs

.PHONY: all rt run deps
