#!/bin/sh
# test.sh - checks of lab 03, run by "make check".
set -eu
out=$(mktemp) conf=$(mktemp); trap 'rm -f "$out" "$conf"' EXIT
fail() { echo "FAIL: $*"; cat "$out"; exit 1; }

$RUN "$BUILD/sigdemo" >"$out" & pid=$!
sleep 0.4; kill -USR2 $pid; kill -USR1 $pid; sleep 0.9; kill -TERM $pid
wait $pid || fail "sigdemo status"
grep -q 'SIGUSR1 received 1' "$out" || fail "SIGUSR1"
grep -q 'SIGTERM is pending' "$out" || fail "SIGTERM not blocked"
grep -q 'clean stop' "$out" || fail "stop"

echo 100 >"$conf"
$RUN "$BUILD/reload" "$conf" >"$out" 2>&1 & pid=$!
sleep 0.5; echo 20 >"$conf"; kill -HUP $pid; sleep 0.3
echo nonsense >"$conf"; kill -HUP $pid; sleep 0.2; kill -TERM $pid
wait $pid || fail "reload status"
grep -q 'period: 20 ms' "$out" || fail "not reloaded"
grep -q 'period stays 20 ms' "$out" || fail "bad file accepted"
grep -q 'clean stop' "$out" || fail "reload stop"
echo "lab 03: OK"
