#!/bin/bash
# test.sh - lab 18: start the chain and check each of its links.
. "$(dirname "$0")/../env.sh"
need expect curl
log=$OUT/chain/test.log
expect "$LABS/18-full-chain/chain.exp" "$LABS/18-full-chain/run.sh" | tr -d '\r' >"$log" ||
    { tail -n 40 "$log"; die "see $log"; }
# check WHAT PATTERN: the console must contain the pattern.
check() {
    grep -Eq "$2" "$log" || die "$1: \"$2\" not found in $log"
    printf 'ok  : %-15s %s\n' "$1" "$(grep -Em1 "$2" "$log" | cut -c1-90)"
}
check "boot loader"   "^U-Boot $UBOOT_VERSION-chain"
check "boot menu"     "Embedded Linux labs"
check "kernel"        "^kernel: Linux $LINUX_VERSION"
check "C library"     "^C library: uClibc-ng $UCLIBC_VERSION"
check "command line"  "^console=ttyAMA0 root=PARTLABEL=rootfs"
check "root (ext4)"   "on / type ext4 \(rw"
check "application"   "^beats"
check "rescue"        "on / type squashfs \(ro"
check "data kept"     "^saved"
check "read-only"     "^touch: .*Read-only file system"
echo "lab 18: OK"
