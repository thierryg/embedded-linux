#!/bin/bash
# run.sh - start the Debian system. "run.sh install" does the second stage.
. "$(dirname "$0")/../env.sh"
disk=$OUT/debian/debian.ext4
args="console=ttyAMA0 root=/dev/vda rw quiet"
[ "${1:-}" != install ] || args="$args init=/first-boot"
# No snapshot here: the disk image keeps what the board writes.
exec qemu-system-aarch64 -M virt -cpu cortex-a53 -smp 4 -m 512M -nographic -no-reboot \
    -kernel "$OUT/kernel/Image" -append "$args" \
    -drive "file=$disk,format=raw,if=none,id=d0" -device virtio-blk-device,drive=d0 \
    -netdev user,id=n0 -device virtio-net-device,netdev=n0
