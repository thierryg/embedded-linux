#!/bin/bash
# build.sh - U-Boot with its environment in flash, and the two flash images.
#
# Results in $LAB_WORK/out/uboot-env:
#   flash0.img       first bank, 64 MiB: U-Boot
#   flash1.img       second bank, 64 MiB: environment, copy, free space
#   factory-env.bin  the environment made by mkenvimage
# The disk is the one of lab 18.
. "$(dirname "$0")/../env.sh"
need make "${CROSS_COMPILE}gcc" truncate

here=$LABS/19-uboot-env
out=$OUT/uboot-env
build=$LAB_WORK/build/u-boot-env
src=$SRC/u-boot-$UBOOT_VERSION
mkdir -p "$out" "$build"
"$LABS/18-full-chain/build.sh"

# umake TARGET...: runs make for U-Boot.
umake() { env -u ARCH make -s -C "$src" O="$build" CROSS_COMPILE="$CROSS_COMPILE" -j"$JOBS" "$@"; }
if [ ! -f "$build/.config" ] || [ "$here/uboot.config" -nt "$build/.config" ]; then
    umake qemu_arm64_defconfig
    (cd "$src" && scripts/kconfig/merge_config.sh -m -O "$build" "$build/.config" \
        "$here/uboot.config" >/dev/null)
    umake olddefconfig
fi
umake
# The default environment compiled in U-Boot, as text.
umake u-boot-initial-env

# --- the environment written in the factory ------------------------------------
# Our values replace the default ones: keep the last definition of each name.
grep -v '^#' "$here/factory-env.txt" | cat "$build/u-boot-initial-env" - |
    awk -F= '/=/ { if (!($1 in v)) n[++c] = $1; v[$1] = $0 } END { for (i = 1; i <= c; i++) print v[n[i]] }' \
    >"$out/factory-env.txt"
# -r: redundant format (one more byte, a counter); -s: CONFIG_ENV_SIZE
"$build/tools/mkenvimage" -r -s 0x40000 -o "$out/factory-env.bin" "$out/factory-env.txt"

# --- the flash images ------------------------------------------------------------
# A blank flash contains 0xff.
blank() { head -c 64M /dev/zero | tr '\0' '\377' >"$1"; }
blank "$out/flash0.img"
blank "$out/flash1.img"
dd if="$build/u-boot.bin" of="$out/flash0.img" conv=notrunc status=none
for offset in 0 256; do
    dd if="$out/factory-env.bin" of="$out/flash1.img" bs=1K seek=$offset conv=notrunc status=none
done
ls -lh "$out"
