#!/bin/bash
# blob.sh - show the binary format of a device tree, as printed in the book, and
# count the device tree files of the kernel.
. "$(dirname "$0")/../../env.sh"
need dtc hexdump
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT

echo "--- a tree with one property and one node"
printf '/dts-v1/;\n/ {\n\tmodel = "tiny";\n\tled { gpio = <4>; };\n};\n' |
    dtc -q -I dts -O dtb -o "$work/tiny.dtb" -
hexdump -C "$work/tiny.dtb"

echo "--- device tree files in Linux $LINUX_VERSION"
fetch "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-$LINUX_VERSION.tar.xz"
tar -tf "$DL/linux-$LINUX_VERSION.tar.xz" >"$work/list"
for suffix in dts dtsi dtso; do
    echo ".$suffix: $(grep -c "\.$suffix\$" "$work/list")"
done
echo "bindings: $(grep -c 'devicetree/bindings/.*\.yaml$' "$work/list")"
