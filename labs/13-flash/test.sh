#!/bin/sh
# test.sh - lab 13, run inside the virtual machine by vm-test.sh.
# Part 1: JFFS2 on simulated NOR flash. Part 2: UBI, SquashFS and UBIFS on
# simulated NAND, joined by overlayfs as in a product.
set -e

echo "--- NOR: 16 MiB, erase blocks of 128 KiB, in RAM"
modprobe mtdram total_size=16384 erase_size=128
cat /proc/mtd
mkdir -p /mnt/nor
mount -t jffs2 mtd0 /mnt/nor
echo "hello flash" >/mnt/nor/file
umount /mnt/nor
mount -t jffs2 mtd0 /mnt/nor        # everything is read again from the flash
grep hello /mnt/nor/file
umount /mnt/nor
rmmod mtdram

echo "--- NAND: 128 MiB, pages of 2 KiB, one bad block"
modprobe nandsim id_bytes=0x20,0xa1,0x00,0x15 badblocks=5
dmesg | grep -i 'nand:' | tail -n 3
mtd=$(sed -n 's/^mtd\([0-9]*\):.*NAND simulator partition 0.*/\1/p' /proc/mtd)
cat /sys/class/mtd/mtd$mtd/erasesize /sys/class/mtd/mtd$mtd/writesize

# This NAND accepts writes of 512 bytes (sub-pages). UBI would then put its two
# headers in one page and get larger logical blocks than those of our images:
# offset 2048 puts the second header in the second page, as ubinize did.
./ubitool attach "$mtd" 2048
# Without a flash programmer: create the volumes, then fill them.
ubimkvol /dev/ubi0 -N rootfs -s 4MiB -t static
ubimkvol /dev/ubi0 -N data -s 16MiB
ubiupdatevol /dev/ubi0_0 rootfs.squashfs
ubiupdatevol /dev/ubi0_1 data.ubifs
echo "bad blocks: $(cat /sys/class/ubi/ubi0/bad_peb_count)"

echo "--- read-only root + writable data"
mkdir -p /mnt/ro /mnt/rw /mnt/root
./ubitool block /dev/ubi0_0
mount -t squashfs -o ro /dev/ubiblock0_0 /mnt/ro
mount -t ubifs ubi0:data /mnt/rw
cat /mnt/rw/settings.conf
mkdir -p /mnt/rw/upper /mnt/rw/work
mount -t overlay -o lowerdir=/mnt/ro,upperdir=/mnt/rw/upper,workdir=/mnt/rw/work overlay /mnt/root
echo "changed" >/mnt/root/etc/hostname
[ "$(cat /mnt/ro/etc/hostname)" = lab ]          # the lower layer is intact
[ "$(cat /mnt/rw/upper/etc/hostname)" = changed ]
echo "factory reset: delete the upper layer"
umount /mnt/root
rm -rf /mnt/rw/upper /mnt/rw/work
mkdir /mnt/rw/upper /mnt/rw/work
mount -t overlay -o lowerdir=/mnt/ro,upperdir=/mnt/rw/upper,workdir=/mnt/rw/work overlay /mnt/root
[ "$(cat /mnt/root/etc/hostname)" = lab ]
df -h /mnt/ro /mnt/rw
echo "largest erase count: $(cat /sys/class/ubi/ubi0/max_ec)"
umount /mnt/root /mnt/rw /mnt/ro
echo "lab 13: OK"
