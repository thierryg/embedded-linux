#!/bin/bash
# migrate-kernel.sh - bring the 2010 kernel configuration to the current kernel.
#
# Usage: migrate-kernel.sh
# Reads  examples/config_linux (Linux 2.6.30.2, i386), never modified
# Writes $LAB_WORK/build/linux-i686/.config   complete configuration
#        $LAB_WORK/out/linux-i686.defconfig   only what differs from the defaults
. "$(dirname "$0")/../env.sh"
need make flex bison gcc

old=$LABS/../examples/config_linux
fetch "https://cdn.kernel.org/pub/linux/kernel/v${LINUX_VERSION%%.*}.x/linux-$LINUX_VERSION.tar.xz"
unpack "linux-$LINUX_VERSION.tar.xz" "linux-$LINUX_VERSION"
build=$LAB_WORK/build/linux-i686
mkdir -p "$build"
cd "$SRC/linux-$LINUX_VERSION"

cp "$old" "$build/.config"
# olddefconfig: keep every known answer, take the default for new questions.
make -s O="$build" ARCH=i386 olddefconfig 2>"$build/migration.log"
# enabled FILE: names of the options set to y or m.
enabled() { grep -E '^CONFIG_[A-Z0-9_]+=(y|m)$' "$1" | cut -d= -f1 | sort; }
echo "enabled in 2010:        $(enabled "$old" | wc -l)"
echo "enabled after migration: $(enabled "$build/.config" | wc -l)"
comm -23 <(enabled "$old") <(enabled "$build/.config") >"$build/lost.txt"
echo "lost on the way:        $(wc -l <"$build/lost.txt") (see $build/lost.txt)"

# Add what a current system needs, and let Kconfig check the result.
scripts/kconfig/merge_config.sh -m -O "$build" "$build/.config" \
    "$LABS/00-from-2010/modern-i686.config" >"$build/merge.log"
make -s O="$build" ARCH=i386 olddefconfig
grep '^CONFIG_' "$LABS/00-from-2010/modern-i686.config" | while read -r line; do
    grep -qxF "$line" "$build/.config" || echo "refused by Kconfig: $line"
done
make -s O="$build" ARCH=i386 savedefconfig
cp "$build/defconfig" "$OUT/linux-i686.defconfig"
echo "result: $OUT/linux-i686.defconfig ($(wc -l <"$OUT/linux-i686.defconfig") lines)"
