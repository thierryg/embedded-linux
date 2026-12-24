#!/bin/sh
# test.sh - checks of lab 01, run by "make check".
set -eu
out=$(mktemp); trap 'rm -f "$out"' EXIT
fail() { echo "FAIL: $*"; cat "$out"; exit 1; }
# expect STATUS COMMAND...: runs spawn and compares its exit status.
expect() {
	want=$1; shift; got=0
	$RUN "$BUILD/spawn" "$@" >"$out" 2>&1 || got=$?
	[ $got -eq "$want" ] || fail "status $got instead of $want for: $*"
}

expect 3 sh -c 'exit 3'
grep -q 'exit status 3' "$out" || fail "exit status"
expect 139 sh -c 'kill -SEGV $$'
grep -q 'killed by signal 11' "$out" || fail "signal message"
expect 127 /no/such/program

$RUN "$BUILD/supervisor" 'sleep 1000' 'exit 1' '(sleep 1 &) ; sleep 1000' >"$out" & pid=$!
sleep 4
kill -TERM $pid; wait $pid || fail "supervisor status"
grep -q '"exit 1" (PID [0-9]*, start 2)' "$out" || fail "no respawn"
grep -q 'reaped orphan' "$out" || fail "orphan not reaped"
grep -q '"sleep 1000" ended (signal 15)' "$out" || fail "service not stopped"
echo "lab 01: OK"
