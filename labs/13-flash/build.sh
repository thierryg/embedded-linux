#!/bin/bash
# build.sh - build the UBIFS and SquashFS images used by the flash lab.
#
# The geometry must be that of the flash. Here: NAND with 2 KiB pages and 128 KiB
# erase blocks. UBI keeps two pages of each block for its headers, so a logical
# erase block holds 128 KiB - 2 x 2 KiB = 126976 bytes.
. "$(dirname "$0")/../env.sh"
need mkfs.ubifs ubinize mksquashfs
out=$OUT/flash; mkdir -p "$out/data"
echo "factory settings" >"$out/data/settings.conf"

# -m page size, -e logical erase block size, -c largest size in blocks
mkfs.ubifs -q -r "$out/data" -m 2048 -e 126976 -c 200 -x zstd -o "$out/data.ubifs"
cp "$OUT/rootfs/rootfs.squashfs" "$out/rootfs.squashfs"

# A complete UBI image, ready to be written in production by a flash programmer.
cat >"$out/ubinize.cfg" <<EOF
[rootfs]
mode=ubi
image=$out/rootfs.squashfs
vol_id=0
vol_type=static
vol_name=rootfs
[data]
mode=ubi
image=$out/data.ubifs
vol_id=1
vol_type=dynamic
vol_name=data
vol_size=8MiB
vol_flags=autoresize
EOF
ubinize -o "$out/flash.ubi" -m 2048 -p 128KiB "$out/ubinize.cfg"
ls -l "$out"/*.{ubifs,squashfs,ubi}
