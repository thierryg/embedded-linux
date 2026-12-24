#!/bin/bash
# vm-test.sh - run a test script inside the virtual machine.
#
# Usage: vm-test.sh [-r] script file...        (run it from the lab directory)
#   -r            use the real-time kernel
#   QEMU_EXTRA    environment variable: more QEMU options
#   KERNEL_EXTRA  environment variable: more kernel parameters
#
# The script and the files are copied to /lab of the initramfs of lab 09,
# together with the kernel modules. rcS runs the script and powers off; the exit
# status is that of the script.
. "$(dirname "$0")/../env.sh"
flags=()
if [ "$1" = -r ]; then flags=(-r); shift; fi
name=kernel; [ ${#flags[@]} -eq 0 ] || name=kernel-rt
base=$OUT/rootfs/initramfs.cpio.gz
[ -f "$OUT/$name/Image" ] || die "build lab 08 first"
[ -f "$base" ] || die "build lab 09 first"

tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tree/lab"
cp -a "$@" "$tmp/tree/lab/"
cp -a "$OUT/$name/lib" "$tmp/tree/"
# The kernel unpacks concatenated cpio archives one after the other.
(cd "$tmp/tree" && find . | cpio -o -H newc --owner 0:0 --quiet | gzip -1) >"$tmp/extra.gz"
cat "$base" "$tmp/extra.gz" >"$tmp/initramfs"

# shellcheck disable=SC2086
timeout "${VM_TIMEOUT:-300}" "$LABS/common/run-qemu.sh" "${flags[@]}" -i "$tmp/initramfs" \
    -a "quiet labtest=${1##*/} ${KERNEL_EXTRA:-}" -- ${QEMU_EXTRA:-} </dev/null |
    tr -d '\r' | tee "$tmp/log"
grep -qx 'LABTEST PASS' "$tmp/log"
