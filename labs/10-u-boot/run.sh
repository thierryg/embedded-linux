#!/bin/bash
# run.sh - start the board from its boot loader.
#
# Usage: run.sh [disk-image]       (default: disk.img)
# Press a key during the countdown to reach the U-Boot prompt.
. "$(dirname "$0")/../env.sh"
cd "$OUT/u-boot"
exec qemu-system-aarch64 -M virt -cpu cortex-a53 -smp 2 -m 256M -nographic -no-reboot \
    -bios u-boot.bin -dtb control.dtb \
    -drive file="${1:-disk.img}",format=raw,if=none,id=d0,snapshot=on \
    -device virtio-blk-device,drive=d0 \
    -netdev user,id=n0 -device virtio-net-device,netdev=n0
