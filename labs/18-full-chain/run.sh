#!/bin/bash
# run.sh - switch the board on: QEMU starts U-Boot, U-Boot does the rest.
#
# QEMU receives neither a kernel nor a command line. Changes on the disk are
# forgotten when QEMU ends; use "run.sh keep" to write them to disk.img.
# Status page of labd: http://127.0.0.1:8080/      To quit: Ctrl+A, then X.
. "$(dirname "$0")/../env.sh"
cd "$OUT/chain"
[ -f disk.img ] || die "run build.sh first"
snapshot=on; [ "${1:-}" != keep ] || snapshot=off
exec qemu-system-aarch64 -M virt -cpu cortex-a53 -smp 2 -m 256M -nographic \
    -bios u-boot.bin \
    -drive "file=disk.img,format=raw,if=none,id=d0,snapshot=$snapshot" \
    -device virtio-blk-device,drive=d0 \
    -netdev user,id=n0,hostfwd=tcp:127.0.0.1:8080-:8080 -device virtio-net-device,netdev=n0
