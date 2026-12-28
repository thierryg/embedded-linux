#!/bin/bash
# test.sh - checks of lab 22, run by "make check".
set -euo pipefail
B=build/arm64
mkdir -p build
./build.sh $B > build/build.log 2>&1 || { tail -30 build/build.log; exit 1; }
RUN="qemu-aarch64 -L /usr/aarch64-linux-gnu -E LD_LIBRARY_PATH=$B/target/usr/lib"

echo "--- options given by pkg-config"
export PKG_CONFIG_SYSROOT_DIR=/staging PKG_CONFIG_LIBDIR=$B/staging/usr/lib/pkgconfig
pkg-config --cflags --libs track
echo "--- names of the library"
aarch64-linux-gnu-readelf -d $B/target/usr/lib/libtrack.so.1 | grep SONAME
aarch64-linux-gnu-readelf -d $B/target/usr/bin/player | grep NEEDED
echo "--- staging, target (bytes)"
for f in usr/lib/libtrack.so.1.2.0 usr/bin/player usr/bin/lister; do
    printf '%-28s %7d %7d\n' $f "$(stat -c %s $B/staging/$f)" "$(stat -c %s $B/target/$f)"
done
echo "--- on the target"
$RUN $B/target/usr/bin/player
$RUN $B/target/usr/bin/lister
mv $B/target/usr/lib/libtrack.so.1 $B/saved
$RUN $B/target/usr/bin/lister 2>&1 | sed "s|$PWD/||" || true
mv $B/saved $B/target/usr/lib/libtrack.so.1
echo "--- bug hunt"
remote/hunt.sh build/remote
echo "lab 22: OK"
