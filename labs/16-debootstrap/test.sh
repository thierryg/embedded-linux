#!/bin/bash
# test.sh - lab 16: both stages, then a normal boot with systemd.
. "$(dirname "$0")/../env.sh"
here=$LABS/16-debootstrap
"$here/build.sh"
"$here/run.sh" install </dev/null | tr -d '\r' | tee "$OUT/debian/stage2.log" | tail -n 4
grep -q 'SECOND STAGE DONE' "$OUT/debian/stage2.log"
expect "$here/login.exp" | tr -d '\r' >"$OUT/debian/login.log"
grep -E 'running$|degraded$|^Debian GNU|^/dev/|^[0-9]+$' "$OUT/debian/login.log"
echo "lab 16: OK"
