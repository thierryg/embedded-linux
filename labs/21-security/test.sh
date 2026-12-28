#!/bin/sh
# test.sh - checks of lab 21, run by "make check".
set -eu
W=$BUILD/work; rm -rf "$W"; mkdir -p "$W"

echo "--- pages";   $RUN "$BUILD/pages"
echo "--- pki";     ./pki.sh "$W/pki"
echo "--- message"; ./message.sh "$W/message"
echo "--- fit";     ./fit.sh "$W/fit"
echo "--- verity";  ./verity.sh "$W/verity" "$W/pki"
echo "--- hsm";     ./hsm.sh "$W/hsm"
echo "--- bundle";  ./bundle.sh "$W/bundle" "$W/pki"

echo "--- confine"
$RUN "$BUILD/confine" none | grep 'the shell runs'
for m in strict filter; do
    r=0; $RUN "$BUILD/confine" $m > "$W/$m.txt" 2>&1 || r=$?
    echo "$m: status $r: $(head -1 "$W/$m.txt")"
    if grep -q 'the shell runs' "$W/$m.txt"; then exit 1; fi
done
$RUN "$BUILD/confine" errno

echo "--- unit"
systemd-analyze security --offline=true --no-pager ./rawsock.service | tail -1
echo "lab 21: OK"
