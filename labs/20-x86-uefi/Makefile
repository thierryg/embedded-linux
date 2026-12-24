# Makefile of lab 20-x86-uefi: MBR, GPT, UEFI and U-Boot on an x86-64 PC.
#   make            build
#   make run-mbr    BIOS and our own MBR (Ctrl+A X to quit)
#   make run-uefi   UEFI firmware, then Linux
#   make run-payload   UEFI firmware, then U-Boot, then Linux
#   make run-firmware  U-Boot as the firmware, then Linux
#   make check      automatic test
all:
	./build.sh

run-%:
	./run.sh $*

check: all
	./test.sh

deps:
	../../scripts/install-deps.sh --labs

.PHONY: all check deps
