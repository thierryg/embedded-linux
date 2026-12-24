#!/bin/bash
# build.sh - make a minimal Debian root file system for 64-bit Arm (as root).
#
# Usage: build.sh [suite] [mirror]
#
# debootstrap works in two stages. The first only downloads and unpacks: it runs
# here. The second executes the installation scripts of the packages, which are
# Arm programs: it runs in the virtual board itself, at its first boot.
#
# udev is necessary even without hot plug: systemd starts a login on the serial
# port only when udev has announced the device.
. "$(dirname "$0")/../env.sh"
need debootstrap mke2fs
[ "$(id -u)" = 0 ] || die "debootstrap needs root (use the container)"
suite=${1:-trixie} mirror=${2:-http://deb.debian.org/debian}
out=$OUT/debian
mkdir -p "$out"

if [ ! -d "$out/rootfs/debootstrap" ]; then
    debootstrap --foreign --arch=arm64 --variant=minbase \
        --include=systemd-sysv,udev,iproute2 "$suite" "$out/rootfs" "$mirror" >"$out/stage1.log"
fi
# first-boot is used as init= once; it finishes the installation.
install -m 0755 "$LABS/16-debootstrap/first-boot" "$out/rootfs/first-boot"
truncate -s 0 "$out/debian.ext4"
mke2fs -q -F -t ext4 -d "$out/rootfs" -L debian "$out/debian.ext4" 1G
du -sh "$out/rootfs"
