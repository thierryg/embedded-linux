#!/bin/bash
# compare.sh - build the same program with several toolchains and compare.
#
# Toolchains, when they are present:
#   glibc    the cross compiler of the distribution
#   musl     Debian's musl for this machine (native, only to compare sizes)
#   uClibc   the toolchains made by Buildroot in lab 11
. "$(dirname "$0")/../env.sh"
here=$LABS/07-toolchain
out=$OUT/toolchain; mkdir -p "$out"

# report NAME COMPILER RUNNER...: builds hello.c twice, prints the sizes, runs it.
report() {
    local name=$1 cc=$2 kind flags; shift 2
    command -v "$cc" >/dev/null || { echo "$name: $cc not found, skipped"; return 0; }
    echo "== $name: $("$cc" -dumpmachine), gcc $("$cc" -dumpfullversion)"
    for kind in dynamic static; do
        flags=(-Os -s); [ $kind = dynamic ] || flags+=(-static)
        "$cc" "${flags[@]}" -o "$out/hello-$name-$kind" "$here/hello.c" || continue
        printf '   %-8s %8d bytes\n' $kind "$(stat -c %s "$out/hello-$name-$kind")"
    done
    readelf -lW "$out/hello-$name-dynamic" | grep interpreter || true
    "$@" "$out/hello-$name-static" || echo "   (cannot run it here)"
}
# libs FILE...: sizes of the shared objects needed on the target.
libs() {
    local f
    for f in "$@"; do
        [ ! -e "$f" ] || printf '   %-24s %8d bytes\n' "$(basename "$f")" "$(stat -Lc %s "$f")"
    done
}

report glibc aarch64-linux-gnu-gcc qemu-aarch64
libs /usr/aarch64-linux-gnu/lib/{libc.so.6,ld-linux-aarch64.so.1}
report musl musl-gcc env
libs /usr/lib/x86_64-linux-musl/libc.so
for board in arm64 i686; do
    arch=aarch64 runner=qemu-aarch64
    [ $board = arm64 ] || { arch=i686; runner=env; }
    host=$LAB_WORK/build/buildroot-$board/host
    report uclibc-$board "$host/bin/$arch-buildroot-linux-uclibc-gcc" $runner
    libs "$LAB_WORK/build/buildroot-$board/target/lib/"{libuClibc-*.so,ld*-uClibc-*.so}
done
