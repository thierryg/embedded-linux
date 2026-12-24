#!/bin/bash
# run.sh - start the i686 system built by lab 11 ("build.sh i686").
#
# Usage: run.sh ["more kernel parameters"]
#
# The command of 2010 (examples/qemu.txt) was:
#   qemu -net user -net nic,model=rtl8139 -kernel bzImage -hda rootfs.ext2
#        -append "root=/dev/sda rw vga=784"
# Today: qemu-system-i386, a serial console instead of a graphic mode, and
# explicit options for the disk.
. "$(dirname "$0")/../env.sh"
need qemu-system-i386
img=$LAB_WORK/build/buildroot-i686/images
[ -f "$img/bzImage" ] || die "run ../11-buildroot/build.sh i686 first"
exec qemu-system-i386 -M pc -cpu pentium3 -m 128M -nographic -no-reboot \
    -kernel "$img/bzImage" -append "root=/dev/sda rw console=ttyS0 ${1:-}" \
    -drive "file=$img/rootfs.ext2,format=raw,snapshot=on" \
    -netdev user,id=n0,hostfwd=tcp:127.0.0.1:8080-:8080 -device rtl8139,netdev=n0
