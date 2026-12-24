#!/bin/sh
# test.sh - lab 17, run inside the virtual machine by vm-test.sh.
set -e
uname -v      # contains PREEMPT_RT with the real-time kernel
echo "--- idle system"
./latency 2000 1500
echo "--- loaded system"
for i in 1 2 3; do (while :; do :; done) & done
(while :; do dd if=/dev/zero of=/tmp/x bs=64k count=100 2>/dev/null; done) &
./latency 2000 1500
echo "lab 17: OK"
