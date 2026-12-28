#!/bin/bash
# build.sh - cross-compile a library and two programs with three build systems.
#
# Usage: build.sh DIRECTORY
# DIRECTORY/staging receives everything needed to compile (headers, .pc files, symbols),
# DIRECTORY/target only what the board needs, stripped.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
W=$1; rm -rf "$W"; mkdir -p "$W"; W=$(cd "$W" && pwd)
export STAGING=$W/staging TARGET=$W/target
mkdir -p "$STAGING" "$TARGET/usr/lib" "$TARGET/usr/bin"

# [snippet:pkgconfig]
# pkg-config must only see the staging directory, and add its path to -I and -L
export PKG_CONFIG_SYSROOT_DIR=$STAGING
export PKG_CONFIG_LIBDIR=$STAGING/usr/lib/pkgconfig:$STAGING/usr/share/pkgconfig
# [/snippet]

# [snippet:three]
# 1. Meson: the library. The prefix is the path on the target, DESTDIR the place now.
meson setup --cross-file "$HERE/arm64.ini" --prefix /usr --libdir lib "$W/libtrack" "$HERE/libtrack"
meson compile -C "$W/libtrack"
DESTDIR=$STAGING meson install -C "$W/libtrack"

# 2. A Makefile
cp -r "$HERE/player" "$W/player"
make -C "$W/player" CC=aarch64-linux-gnu-gcc
make -C "$W/player" DESTDIR="$STAGING" install

# 3. CMake
cmake -S "$HERE/lister" -B "$W/lister" -DCMAKE_TOOLCHAIN_FILE="$HERE/arm64.cmake" \
      -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=RelWithDebInfo
cmake --build "$W/lister"
DESTDIR=$STAGING cmake --install "$W/lister"
# [/snippet]

# [snippet:target]
# From staging to target: the programs, and the library under its SONAME
cp -a "$STAGING"/usr/bin/{player,lister} "$TARGET/usr/bin/"
cp -a "$STAGING"/usr/lib/libtrack.so.1* "$TARGET/usr/lib/"
find "$TARGET" -type f -exec aarch64-linux-gnu-strip {} +
# [/snippet]
