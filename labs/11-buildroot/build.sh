#!/bin/bash
# build.sh - build a complete system (toolchain, kernel, root file system).
#
# Usage: build.sh [arm64|i686] [make-target...]
#   build.sh                     64-bit Arm system
#   build.sh i686                the 2010 lab with current versions
#   build.sh arm64 menuconfig    any Buildroot target after the configuration
#
# Buildroot itself is not modified: our packages, configurations and files live
# in external/ (BR2_EXTERNAL), the products in $LAB_WORK/build/buildroot-*.
. "$(dirname "$0")/../env.sh"
need make gcc g++ rsync cpio unzip bc file wget

board=${1:-arm64}
[ $# -eq 0 ] || shift
defconfig=emblab_${board}_defconfig
external=$LABS/11-buildroot/external
[ -f "$external/configs/$defconfig" ] || die "unknown board: $board"

fetch "https://buildroot.org/downloads/buildroot-$BUILDROOT_VERSION.tar.xz"
unpack "buildroot-$BUILDROOT_VERSION.tar.xz" "buildroot-$BUILDROOT_VERSION"
build=$LAB_WORK/build/buildroot-$board
mkdir -p "$build"

# Use a C library newer than the one Buildroot ships: point the package to an
# unpacked source tree. Buildroot then skips the download and its own patches.
fetch "https://downloads.uclibc-ng.org/releases/$UCLIBC_VERSION/uClibc-ng-$UCLIBC_VERSION.tar.xz"
unpack "uClibc-ng-$UCLIBC_VERSION.tar.xz" "uClibc-ng-$UCLIBC_VERSION"
echo "UCLIBC_OVERRIDE_SRCDIR = $SRC/uClibc-ng-$UCLIBC_VERSION" >"$build/local.mk"

# ARCH and CROSS_COMPILE describe our other labs; Buildroot has its own values.
unset ARCH CROSS_COMPILE
export BR2_DL_DIR=$DL/buildroot
# Archives of the local cache, if there is one, before the network.
primary=()
[ ! -d "$LAB_CACHE/buildroot" ] || primary=("BR2_PRIMARY_SITE=file://$LAB_CACHE/buildroot")
brmake() {
    make -C "$SRC/buildroot-$BUILDROOT_VERSION" O="$build" BR2_EXTERNAL="$external" "${primary[@]}" "$@"
}
[ -f "$build/.config" ] || brmake "$defconfig"
if [ $# -gt 0 ]; then brmake "$@"; exit; fi

brmake BR2_JLEVEL="$JOBS" >"$build/build.log" 2>&1 || {
    tail -n 30 "$build/build.log" >&2; die "see $build/build.log"; }
ls -lh "$build/images"
