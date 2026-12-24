# env.sh - settings shared by all labs. Source it; do not execute it.
#
# Variables that you may set before calling a lab:
#   LAB_WORK       where sources and builds go (default: ~/embedded-lab)
#   CROSS_COMPILE  prefix of the cross toolchain
#   JOBS           number of parallel jobs
#   LAB_CACHE      directory of archives already downloaded (default: cache/)
# shellcheck shell=bash
set -euo pipefail

LABS=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export LABS
export LAB_WORK=${LAB_WORK:-$HOME/embedded-lab}
export JOBS=${JOBS:-$(nproc)}
export ARCH=arm64
export CROSS_COMPILE=${CROSS_COMPILE:-aarch64-linux-gnu-}

# Versions used by the book. Change them here, then update labs/sha256sums.
export LINUX_VERSION=${LINUX_VERSION:-7.3.11}
export BUSYBOX_VERSION=${BUSYBOX_VERSION:-1.38.0}
export BUILDROOT_VERSION=${BUILDROOT_VERSION:-2026.11}
export UCLIBC_VERSION=${UCLIBC_VERSION:-1.0.60}
export UBOOT_VERSION=${UBOOT_VERSION:-2026.10}

export DL=$LAB_WORK/dl SRC=$LAB_WORK/src OUT=$LAB_WORK/out
export LAB_CACHE=${LAB_CACHE:-$(dirname "$LABS")/cache}
mkdir -p "$DL" "$SRC" "$OUT"

# die MESSAGE: prints an error and stops the lab.
die() { echo "error: $*" >&2; exit 1; }

# need COMMAND...: checks that the commands exist.
need() {
    local c
    for c in "$@"; do
        command -v "$c" >/dev/null || die "$c not found; run 'make deps'"
    done
}

# fetch URL: puts a file into $DL, from the local cache or from the network, and
# checks its SHA-256 sum.
fetch() {
    local file=${1##*/}
    if [ ! -f "$DL/$file" ] && [ -f "$LAB_CACHE/$file" ]; then
        cp "$LAB_CACHE/$file" "$DL/$file.part"
        mv "$DL/$file.part" "$DL/$file"
    elif [ ! -f "$DL/$file" ]; then
        echo "downloading $file"
        curl -fL --retry 3 -sS -o "$DL/$file.part" "$1"
        mv "$DL/$file.part" "$DL/$file"
    fi
    if grep -q "  $file\$" "$LABS/sha256sums"; then
        (cd "$DL" && grep "  $file\$" "$LABS/sha256sums" | sha256sum -c --quiet -) ||
            die "$file is corrupt; delete $DL/$file"
    else
        echo "warning: no checksum recorded for $file" >&2
    fi
}

# unpack ARCHIVE DIRECTORY: extracts an archive of $DL once into $SRC/DIRECTORY,
# whatever the name of its own top directory is.
unpack() {
    [ ! -d "$SRC/$2" ] || return 0
    rm -rf "$SRC/$2.tmp"; mkdir "$SRC/$2.tmp"
    tar -xf "$DL/$1" --strip-components=1 -C "$SRC/$2.tmp"
    mv "$SRC/$2.tmp" "$SRC/$2"
}
