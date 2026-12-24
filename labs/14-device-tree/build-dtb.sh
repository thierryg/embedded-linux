#!/bin/bash
# build-dtb.sh - get the device tree of the machine and apply the overlay.
#
# Results in $LAB_WORK/out/dt: virt.dts (readable), virt.dtb (with symbols),
# lab-overlay.dtbo, lab.dtb (the merged tree, given to QEMU with -dtb).
. "$(dirname "$0")/../env.sh"
need dtc fdtoverlay cpp qemu-system-aarch64
out=$OUT/dt; mkdir -p "$out"
here=$LABS/14-device-tree

# The same options as run-qemu.sh, or the memory size would be wrong.
qemu-system-aarch64 -M virt,dumpdtb="$out/raw.dtb" -cpu cortex-a53 -smp 2 -m 256M \
    -nic none -nographic >/dev/null 2>&1
dtc -q -I dtb -O dts -o "$out/virt.dts" "$out/raw.dtb"

# An overlay names the nodes it uses by their labels. The tree made by QEMU has
# none: add one, and compile with -@ to keep the labels in /__symbols__.
{ cat "$out/virt.dts"; echo 'gpio0: &{/pl061@9030000} { };'; } |
    dtc -q -@ -I dts -O dtb -o "$out/virt.dtb" -

# #define lines are not device tree syntax: the C preprocessor goes first.
cpp -nostdinc -undef -x assembler-with-cpp -P "$here/lab-overlay.dts" |
    dtc -@ -I dts -O dtb -o "$out/lab-overlay.dtbo" -
fdtoverlay -i "$out/virt.dtb" -o "$out/lab.dtb" "$out/lab-overlay.dtbo"
dtc -q -I dtb -O dts "$out/lab.dtb" | sed -n '/blinker {/,/};/p'
