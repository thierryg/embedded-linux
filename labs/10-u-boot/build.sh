#!/bin/bash
# build.sh - build U-Boot, a signed boot image and the disk that carries it.
#
# Results in $LAB_WORK/out/u-boot:
#   u-boot.bin       the boot loader, started by QEMU in place of the firmware
#   virt.dtb         control device tree: machine description + public key
#   keys/dev.key     private key (a real one never leaves a safe place)
#   image.itb        signed kernel + device tree + initramfs
#   disk.img         GPT disk with image.itb in a FAT partition
#   disk-bad.img     the same with one modified byte in the kernel
. "$(dirname "$0")/../env.sh"
need make "${CROSS_COMPILE}gcc" qemu-system-aarch64 openssl mkimage dtc genimage mcopy

here=$LABS/10-u-boot
out=$OUT/u-boot
build=$LAB_WORK/build/u-boot
mkdir -p "$out/keys" "$build"
# Official site: https://ftp.denx.de/pub/u-boot/ (this mirror serves the same file)
fetch "https://sources.buildroot.net/uboot/u-boot-$UBOOT_VERSION.tar.bz2"
unpack "u-boot-$UBOOT_VERSION.tar.bz2" "u-boot-$UBOOT_VERSION"

# --- 1. U-Boot ---------------------------------------------------------------
cd "$SRC/u-boot-$UBOOT_VERSION"
unset ARCH    # U-Boot finds the architecture in its configuration
umake() { make -s O="$build" CROSS_COMPILE="$CROSS_COMPILE" -j"$JOBS" "$@"; }
if [ "$here/uboot.config" -nt "$build/.config" ]; then
    umake qemu_arm64_defconfig
    scripts/kconfig/merge_config.sh -m -O "$build" "$build/.config" "$here/uboot.config" >/dev/null
    umake olddefconfig
fi
umake
cp "$build/u-boot.bin" "$out/"

# --- 2. keys and device tree ---------------------------------------------------
cd "$out"
if [ ! -f keys/dev.key ]; then
    openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out keys/dev.key 2>/dev/null
    openssl req -batch -new -x509 -key keys/dev.key -out keys/dev.crt -subj "/CN=lab" -days 3650
fi
# QEMU generates the device tree of the virt machine; ask for a copy. The options
# must be those of run.sh: with -bios, for example, the machine has no PL061 GPIO
# controller, and a kernel told that there is one crashes when it looks for it.
qemu-system-aarch64 -M virt,dumpdtb=virt.dtb -bios u-boot.bin -cpu cortex-a53 -smp 2 -m 256M -nographic \
    -netdev user,id=n0 -device virtio-net-device,netdev=n0 >/dev/null 2>&1

# --- 3. signed image -----------------------------------------------------------
gzip -9nc "$OUT/kernel/Image" >Image.gz
cp "$OUT/rootfs/initramfs.cpio.gz" .
cp "$here/image.its" .
# -k: sign with keys/dev.key; -K: store the public key in the control tree;
# -r: U-Boot must refuse an image that this key has not signed.
cp virt.dtb control.dtb
mkimage -f image.its -k keys -K control.dtb -r image.itb >mkimage.log
grep -E 'Sign (algo|value)' mkimage.log | head -n 2 | cut -c1-80

# --- 4. disks --------------------------------------------------------------------
# make_disk IMAGE NAME: puts a FIT image on a partitioned disk image.
make_disk() {
    rm -rf gi; mkdir -p gi/in gi/root
    cp "$1" gi/in/image.itb
    cat >gi/genimage.cfg <<EOF
image boot.vfat { vfat { files = { "image.itb" } } size = 32M }
image $2 { hdimage { partition-table-type = "gpt" } partition boot { image = "boot.vfat" } }
EOF
    genimage --config gi/genimage.cfg --inputpath gi/in --outputpath gi/out \
        --rootpath gi/root --tmppath gi/tmp >genimage.log 2>&1 || { cat genimage.log; die genimage; }
    mv "gi/out/$2" "$2"; rm -rf gi
}
make_disk image.itb disk.img
# Change one byte in the middle of the compressed kernel.
cp image.itb bad.itb
printf '\377' | dd of=bad.itb bs=1 seek=1000000 conv=notrunc status=none
cmp -s image.itb bad.itb && die "the byte was already 0xff, choose another one"
make_disk bad.itb disk-bad.img
ls -lh u-boot.bin image.itb disk.img
