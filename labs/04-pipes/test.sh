#!/bin/sh
# test.sh - checks of lab 04, run by "make check".
set -eu
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

n=$($RUN "$BUILD/pipeline" 'seq 1 100000' 'wc -l' 2>/dev/null)
[ "$n" -eq 100000 ] || fail "pipeline counted $n"
# "yes" never ends by itself: SIGPIPE must stop it (128 + 13 = 141).
$RUN "$BUILD/pipeline" 'exec yes' 'head -n 1' >/dev/null 2>"$dir/err"
grep -q 'statuses: 141 0' "$dir/err" || fail "SIGPIPE: $(cat "$dir/err")"

$RUN "$BUILD/fifolog" "$dir/f" "$dir/log" 100 & pid=$!
while [ ! -p "$dir/f" ]; do sleep 0.1; done
for i in 1 2 3 4 5 6 7 8 9 10; do echo "event $i" >"$dir/f"; done
sleep 0.3; kill $pid; wait $pid || fail "fifolog status"
grep -q 'event 10' "$dir/log" || fail "last event lost"
[ -f "$dir/log.0" ] || fail "no rotation"
[ ! -e "$dir/f" ] || fail "FIFO not removed"
echo "lab 04: OK"
