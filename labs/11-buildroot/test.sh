#!/bin/bash
# test.sh - start a system built by Buildroot and look at it from outside.
# Usage: test.sh [run-script]      (default: run.sh of this directory)
. "$(dirname "$0")/../env.sh"
log=$OUT/buildroot-test.log
expect "$LABS/11-buildroot/login.exp" "$(realpath "${1:-$LABS/11-buildroot/run.sh}")" |
    tr -d '\r' | tee "$log" | sed -n '/login: /,$p'
grep -q 'C library: uClibc-ng' "$log" || die "labinfo"
grep -Eq '^beats' "$log" || die "labd does not answer"
grep -q 'Stopping labd: OK' "$log" || die "labd does not stop"
echo "system: OK"
