#!/bin/sh
# test.sh - checks of lab 05, run by "make check".
set -eu
$RUN "$BUILD/shmring" 5000
$RUN "$BUILD/posixipc" 5000
out=$($RUN "$BUILD/msgq")
echo "$out"
[ "$(echo "$out" | sed -n 2p)" = "type 1: door open" ] || { echo "FAIL: priority"; exit 1; }
echo "lab 05: OK"
