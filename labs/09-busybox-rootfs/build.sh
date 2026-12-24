#!/bin/bash
# build.sh - build BusyBox and assemble a root file system from nothing.
#
# Usage: build.sh
# Results in $LAB_WORK/out/rootfs:
#   root/            the directory tree
#   initramfs.cpio.gz, rootfs.squashfs, rootfs.ext4   the same tree, three ways
. "$(dirname "$0")/../env.sh"
need make "${CROSS_COMPILE}gcc" cpio gzip mksquashfs mke2fs

here=$LABS/09-busybox-rootfs
fetch "https://busybox.net/downloads/busybox-$BUSYBOX_VERSION.tar.bz2"
unpack "busybox-$BUSYBOX_VERSION.tar.bz2" "busybox-$BUSYBOX_VERSION"
build=$LAB_WORK/build/busybox
out=$OUT/rootfs
root=$out/root
mkdir -p "$build" "$out"

# --- 1. BusyBox -------------------------------------------------------------
cd "$SRC/busybox-$BUSYBOX_VERSION"
bmake() { make -s O="$build" ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" "$@"; }
if [ ! -f "$build/.config" ]; then
    bmake defconfig >/dev/null
    # BusyBox has no merge_config.sh: replace the lines, then let oldconfig check.
    while IFS='=' read -r option value; do
        sed -i "/^$option=/d; /^# $option is not set/d" "$build/.config"
        if [ "$value" = n ]; then echo "# $option is not set"; else echo "$option=$value"; fi \
            >>"$build/.config"
    done < <(grep '^CONFIG_' "$here/busybox.config")
    yes '' | bmake oldconfig >/dev/null || true
fi
bmake -j"$JOBS" 2>"$build/build.log" || { tail "$build/build.log"; die "BusyBox build"; }

# --- 2. the tree ------------------------------------------------------------
rm -rf "${root:?}"
mkdir -p "$root"/{bin,sbin,etc,dev,proc,sys,run,tmp,root,mnt,lab,var/log,usr/{bin,sbin}}
bmake CONFIG_PREFIX="$root" install >/dev/null
cp -a "$here/skeleton/." "$root/"
chmod +x "$root"/etc/init.d/* "$root/usr/share/udhcpc/default.script"
chmod 1777 "$root/tmp"
ln -s /run/resolv.conf "$root/etc/resolv.conf"
# An initramfs starts /init; other root file systems start /sbin/init.
ln -s /sbin/init "$root/init"

# --- 3. the images ----------------------------------------------------------
# No root privilege needed: each tool can force the owner to 0:0.
(cd "$root" && find . -print0 | sort -z |
    cpio --null -o -H newc --owner 0:0 --quiet --reproducible) |
    gzip -9n >"$out/initramfs.cpio.gz"
mksquashfs "$root" "$out/rootfs.squashfs" -all-root -noappend -comp xz -quiet -no-progress
rm -f "$out/rootfs.ext4"
mke2fs -q -t ext4 -d "$root" -E root_owner=0:0 -L rootfs "$out/rootfs.ext4" 16M

"${CROSS_COMPILE}size" "$build/busybox"
du -sh "$root"
ls -lh "$out" | grep -v ' root$'
