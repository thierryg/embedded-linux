#!/bin/bash
# test.sh - lab 10: the signed image must start, the modified one must not.
. "$(dirname "$0")/../env.sh"
log=$OUT/u-boot/test.log

timeout 90 "$LABS/10-u-boot/run.sh" disk.img </dev/null | tr -d '\r' >"$log" || true
grep -E 'U-Boot 20|Hash|system ready' "$log" || true
grep -q 'sha256,rsa2048:dev+ OK' "$log" || { tail -n 30 "$log"; die "signature not checked"; }
grep -q 'system ready' "$log" || { tail -n 30 "$log"; die "Linux did not start"; }

timeout 40 "$LABS/10-u-boot/run.sh" disk-bad.img </dev/null | tr -d '\r' >"$log" || true
grep -iE "bad|error" "$log" || true
grep -q 'system ready' "$log" && die "a modified image was started"
grep -q 'Bad hash' "$log" || { tail -n 30 "$log"; die "unexpected failure"; }
echo "lab 10: OK"
