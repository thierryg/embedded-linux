#!/bin/bash
# build.sh - download, configure and cross-compile the kernel of the labs.
#
# Usage: build.sh          standard kernel     -> $LAB_WORK/out/kernel
#        build.sh rt       PREEMPT_RT kernel   -> $LAB_WORK/out/kernel-rt
#        build.sh config   stop after the configuration (to run menuconfig)
. "$(dirname "$0")/../env.sh"
need make flex bison bc "${CROSS_COMPILE}gcc"

here=$LABS/08-kernel
flavor=${1:-}
name=kernel fragments=("$here/virt.config")
if [ "$flavor" = rt ]; then name=kernel-rt; fragments+=("$here/rt.config"); fi

fetch "https://cdn.kernel.org/pub/linux/kernel/v${LINUX_VERSION%%.*}.x/linux-$LINUX_VERSION.tar.xz"
unpack "linux-$LINUX_VERSION.tar.xz" "linux-$LINUX_VERSION"

# The sources stay clean: all products go to a separate build directory (O=).
build=$LAB_WORK/build/$name
mkdir -p "$build" "$OUT/$name"
cd "$SRC/linux-$LINUX_VERSION"
kmake() { make -s O="$build" -j"$JOBS" "$@"; }

# Start again from the fragments when one of them has changed.
stale=no
for f in "${fragments[@]}"; do [ "$f" -nt "$build/.config" ] && stale=yes; done
if [ $stale = yes ]; then
    KCONFIG_ALLCONFIG=<(cat "${fragments[@]}") kmake allnoconfig
fi
# Report every option of the fragments that Kconfig did not accept.
for f in "${fragments[@]}"; do
    while IFS='=' read -r option value; do
        # A later fragment may override an earlier one.
        last=$(cat "${fragments[@]}" | grep "^$option=" | tail -n 1)
        [ "$last" = "$option=$value" ] || continue
        if [ "$value" = n ]; then ! grep -q "^$option=" "$build/.config"
        else grep -qxF "$option=$value" "$build/.config"; fi ||
            echo "not set as requested: $option=$value"
    done < <(grep '^CONFIG_' "$f")
done
[ "$flavor" != config ] || { echo "configuration: $build/.config"; exit 0; }

kmake Image modules
kmake INSTALL_MOD_PATH="$OUT/$name" INSTALL_MOD_STRIP=1 modules_install
cp "$build/arch/arm64/boot/Image" "$build/.config" "$build/System.map" "$OUT/$name/"
"${CROSS_COMPILE}size" "$build/vmlinux"
ls -lh "$OUT/$name/Image"
