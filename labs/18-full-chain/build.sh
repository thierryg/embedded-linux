#!/bin/bash
# build.sh - build every link of the chain and put it on one disk.
#
#   U-Boot   compiled here from its sources
#   Linux    \
#   uClibc-ng } compiled by Buildroot in lab 11 (built now if it is missing)
#   BusyBox  /
#
# Results in $LAB_WORK/out/chain: u-boot.bin, disk.img
. "$(dirname "$0")/../env.sh"
need make "${CROSS_COMPILE}gcc" genimage mcopy

here=$LABS/18-full-chain
out=$OUT/chain
build=$LAB_WORK/build/u-boot-chain
system=$LAB_WORK/build/buildroot-arm64/images
mkdir -p "$out" "$build"

# --- 1. boot loader ----------------------------------------------------------
fetch "https://sources.buildroot.net/uboot/u-boot-$UBOOT_VERSION.tar.bz2"
unpack "u-boot-$UBOOT_VERSION.tar.bz2" "u-boot-$UBOOT_VERSION"
# umake TARGET...: runs make for U-Boot, which finds ARCH in its configuration.
umake() {
    env -u ARCH make -s -C "$SRC/u-boot-$UBOOT_VERSION" O="$build" \
        CROSS_COMPILE="$CROSS_COMPILE" -j"$JOBS" "$@"
}
if [ ! -f "$build/.config" ] || [ "$here/uboot.config" -nt "$build/.config" ]; then
    umake qemu_arm64_defconfig
    (cd "$SRC/u-boot-$UBOOT_VERSION" &&
        scripts/kconfig/merge_config.sh -m -O "$build" "$build/.config" "$here/uboot.config" >/dev/null)
    umake olddefconfig
fi
umake
cp "$build/u-boot.bin" "$out/"

# --- 2. kernel and root file system ------------------------------------------
[ -f "$system/Image" ] && [ -f "$system/rootfs.squashfs" ] || "$LABS/11-buildroot/build.sh" arm64

# --- 3. disk -----------------------------------------------------------------
work=$out/genimage
rm -rf "${work:?}"; mkdir -p "$work/in" "$work/root"
cp "$system/Image" "$system/rootfs.ext2" "$system/rootfs.squashfs" "$here/extlinux.conf" "$work/in/"
genimage --config "$here/genimage.cfg" --inputpath "$work/in" --outputpath "$work/out" \
    --rootpath "$work/root" --tmppath "$work/tmp" >"$out/genimage.log" 2>&1 ||
    { cat "$out/genimage.log"; die genimage; }
mv "$work/out/disk.img" "$out/"; rm -rf "${work:?}"
ls -lh "$out/u-boot.bin" "$out/disk.img"
