#!/bin/sh
# test.sh - checks of lab 02, run by "make check".
set -eu
$RUN "$BUILD/race" 200000
$RUN "$BUILD/sensor" 100
echo "lab 02: OK"
