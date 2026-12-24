#!/bin/bash
# run.sh - start the board from its flash. Usage: run.sh [keep]
#   keep   write the changes to flash1.img and disk.img (default: forget them)
. "$(dirname "$0")/../env.sh"
cd "$OUT/uboot-env"
[ -f flash0.img ] || die "run build.sh first"
snapshot=on; [ "${1:-}" != keep ] || snapshot=off
exec qemu-system-aarch64 -M virt -cpu cortex-a53 -smp 2 -m 256M -nographic \
    -drive "if=pflash,unit=0,format=raw,readonly=on,file=flash0.img" \
    -drive "if=pflash,unit=1,format=raw,snapshot=$snapshot,file=flash1.img" \
    -drive "file=$OUT/chain/disk.img,format=raw,if=none,id=d0,snapshot=$snapshot" \
    -device virtio-blk-device,drive=d0 \
    -netdev user,id=n0,hostfwd=tcp:127.0.0.1:8080-:8080 -device virtio-net-device,netdev=n0
