#!/bin/bash
# run.sh - start the arm64 system built by build.sh.
#
# Usage: run.sh ["more kernel parameters"]
# The status page of labd is then at http://127.0.0.1:8080/ on the host.
. "$(dirname "$0")/../env.sh"
need qemu-system-aarch64
img=$LAB_WORK/build/buildroot-arm64/images
[ -f "$img/Image" ] || die "run build.sh first"
exec qemu-system-aarch64 -M virt -cpu cortex-a53 -smp 2 -m 256M -nographic -no-reboot \
    -kernel "$img/Image" -append "root=/dev/vda rw console=ttyAMA0 ${1:-}" \
    -drive "file=$img/rootfs.ext2,format=raw,if=none,id=d0,snapshot=on" \
    -device virtio-blk-device,drive=d0 \
    -netdev user,id=n0,hostfwd=tcp:127.0.0.1:8080-:8080 -device virtio-net-device,netdev=n0
