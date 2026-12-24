#!/bin/bash
# build.sh - everything needed to compare the ways to start an x86-64 machine.
#
# Results in $LAB_WORK/out/x86:
#   mbr.img           small disk with our own MBR and VBR
#   bzImage.efi       Linux + command line + initramfs in one EFI program
#   u-boot.rom        U-Boot as firmware (in place of the BIOS or UEFI)
#   u-boot-payload.efi  U-Boot as an EFI program
#   direct.img        GPT disk: the ESP contains Linux as BOOTX64.EFI
#   payload.img       GPT disk: the ESP contains U-Boot as BOOTX64.EFI
. "$(dirname "$0")/../env.sh"
need gcc objcopy sfdisk genimage mcopy make cpio
[ "$(uname -m)" = x86_64 ] || die "this lab uses the native compiler of an x86-64 machine"

here=$LABS/20-x86-uefi
out=$OUT/x86
mkdir -p "$out"
unset ARCH CROSS_COMPILE

# --- 1. MBR disk ---------------------------------------------------------------
# sector NAME ADDRESS: assembles NAME.S for the given address, as a raw binary.
sector() {
    gcc -m32 -c -o "$out/$1.o" "$here/$1.S"
    ld -m elf_i386 -Ttext="$2" -e _start -o "$out/$1.elf" "$out/$1.o"
    objcopy -O binary -j .text "$out/$1.elf" "$out/$1.bin"
}
# The MBR copies itself to 0x600, but its first instructions run at 0x7c00: they
# use no absolute address before the jump.
sector mbr 0x600
sector vbr 0x7c00
truncate -s 8M "$out/mbr.img"
sfdisk -q "$out/mbr.img" <<EOF
label: dos
start=2048, size=4096, type=c
start=6144, size=8192, type=83, bootable
EOF
dd if="$out/mbr.bin" of="$out/mbr.img" bs=446 count=1 conv=notrunc status=none
dd if="$out/vbr.bin" of="$out/mbr.img" bs=512 seek=6144 conv=notrunc status=none

# --- 2. initramfs and kernel -----------------------------------------------------
fetch "https://busybox.net/downloads/busybox-$BUSYBOX_VERSION.tar.bz2"
unpack "busybox-$BUSYBOX_VERSION.tar.bz2" "busybox-$BUSYBOX_VERSION"
bb=$LAB_WORK/build/busybox-x86
if [ ! -x "$bb/busybox" ]; then
    mkdir -p "$bb"
    make -s -C "$SRC/busybox-$BUSYBOX_VERSION" O="$bb" defconfig >/dev/null
    sed -i 's/^# CONFIG_STATIC is not set/CONFIG_STATIC=y/; s/^CONFIG_TC=y/# CONFIG_TC is not set/' "$bb/.config"
    make -s -C "$bb" -j"$JOBS" >"$out/busybox.log" 2>&1 || { tail "$out/busybox.log"; die busybox; }
fi
root=$out/root
rm -rf "${root:?}"; mkdir -p "$root"/{bin,dev,proc,sys,mnt}
cp "$bb/busybox" "$root/bin/"
for a in $("$bb/busybox" --list); do ln -sf busybox "$root/bin/$a"; done
install -m 755 "$here/init" "$root/init"
(cd "$root" && find . | cpio -o -H newc -R 0:0 --quiet) >"$out/initramfs.cpio"

fetch "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-$LINUX_VERSION.tar.xz"
unpack "linux-$LINUX_VERSION.tar.xz" "linux-$LINUX_VERSION"
kb=$LAB_WORK/build/kernel-x86
mkdir -p "$kb"
sed "s|@INITRAMFS@|$out/initramfs.cpio|" "$here/x86_64.config" >"$out/x86_64.config"
make -s -C "$SRC/linux-$LINUX_VERSION" O="$kb" ARCH=x86_64 allnoconfig
(cd "$SRC/linux-$LINUX_VERSION" &&
    scripts/kconfig/merge_config.sh -m -O "$kb" "$kb/.config" "$out/x86_64.config" >/dev/null)
make -s -C "$kb" ARCH=x86_64 olddefconfig
grep '^CONFIG' "$out/x86_64.config" | while read -r o; do
    grep -qxF "$o" "$kb/.config" || echo "not set as requested: $o"
done
make -s -C "$kb" ARCH=x86_64 -j"$JOBS" bzImage
cp "$kb/arch/x86/boot/bzImage" "$out/bzImage.efi"

# --- 3. U-Boot, twice --------------------------------------------------------------
fetch "https://sources.buildroot.net/uboot/u-boot-$UBOOT_VERSION.tar.bz2"
unpack "u-boot-$UBOOT_VERSION.tar.bz2" "u-boot-$UBOOT_VERSION"
# uboot NAME DEFCONFIG: builds U-Boot with the fragment uboot-NAME.config.
uboot() {
    local b=$LAB_WORK/build/u-boot-x86-$1 s=$SRC/u-boot-$UBOOT_VERSION
    mkdir -p "$b"
    make -s -C "$s" O="$b" "$2"
    (cd "$s" && scripts/kconfig/merge_config.sh -m -O "$b" "$b/.config" "$here/uboot-$1.config" >/dev/null)
    make -s -C "$s" O="$b" olddefconfig
    make -s -C "$s" O="$b" -j"$JOBS" >"$out/uboot-$1.log" 2>&1 || { tail -n 20 "$out/uboot-$1.log"; die "U-Boot $1"; }
}
uboot firmware qemu-x86_64_defconfig
uboot payload efi-x86_payload64_defconfig
cp "$LAB_WORK/build/u-boot-x86-firmware/u-boot.rom" "$LAB_WORK/build/u-boot-x86-payload/u-boot-payload.efi" "$out/"

# --- 4. GPT disks with an EFI system partition ----------------------------------------
# gpt_disk IMAGE PROGRAM: puts PROGRAM at the standard place of removable media.
gpt_disk() {
    rm -rf "${out:?}/gi"; mkdir -p "$out/gi/in" "$out/gi/root"
    cp "$2" "$out/gi/in/BOOTX64.EFI"; cp "$out/bzImage.efi" "$out/gi/in/bzImage"
    cat >"$out/gi/g.cfg" <<EOF
image esp.vfat { vfat { file EFI/BOOT/BOOTX64.EFI { image = "BOOTX64.EFI" } file bzImage { image = "bzImage" } } size = 40M }
image $1 { hdimage { partition-table-type = "gpt" align = 1M } partition ESP { image = "esp.vfat" partition-type-uuid = "U" } }
EOF
    genimage --config "$out/gi/g.cfg" --inputpath "$out/gi/in" --outputpath "$out/gi/out" \
        --rootpath "$out/gi/root" --tmppath "$out/gi/tmp" >"$out/genimage.log" 2>&1 || { cat "$out/genimage.log"; die genimage; }
    mv "$out/gi/out/$1" "$out/"; rm -rf "${out:?}/gi"
}
gpt_disk direct.img "$out/bzImage.efi"
gpt_disk payload.img "$out/u-boot-payload.efi"
ls -lh "$out"/*.img "$out"/*.efi "$out/u-boot.rom" "$out"/*.bin
