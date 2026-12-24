#!/bin/bash
# run-qemu.sh - start the virtual board of the labs.
#
# Usage: run-qemu.sh [-r] [-i initramfs | -d disk-image]... [-a "kernel args"] [-- qemu options]
#   -i FILE   initramfs                      (default: the one of lab 09)
#   -d FILE   disk image, seen as /dev/vda; the kernel mounts it as root
#   -r        real-time kernel of lab 08
#   -a ARGS   more kernel parameters
# To leave QEMU: Ctrl+A, then X.
. "$(dirname "$0")/../env.sh"
need qemu-system-aarch64

kernel=$OUT/kernel/Image initrd="" disk="" append=""
while getopts "ri:d:a:" opt; do
    case $opt in
        r) kernel=$OUT/kernel-rt/Image ;;
        i) initrd=$OPTARG ;;
        d) disk=$OPTARG ;;
        a) append=$OPTARG ;;
        *) die "see the header of $0" ;;
    esac
done
shift $((OPTIND - 1))

args=(-M virt -cpu cortex-a53 -smp 2 -m 256M -nographic -no-reboot
      -kernel "$kernel"
      -netdev user,id=n0 -device virtio-net-device,netdev=n0)
if [ -n "$disk" ]; then
    # snapshot=on: writes go to a temporary file, the image is not modified.
    args+=(-drive "file=$disk,format=raw,if=none,id=d0,snapshot=on"
           -device virtio-blk-device,drive=d0)
    append="root=/dev/vda ${append:-rw}"
else
    args+=(-initrd "${initrd:-$OUT/rootfs/initramfs.cpio.gz}")
fi
exec qemu-system-aarch64 "${args[@]}" -append "console=ttyAMA0 $append" "$@"
