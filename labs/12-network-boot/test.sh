#!/bin/bash
# test.sh - lab 12: boot from the network, then look at the file it wrote.
. "$(dirname "$0")/../env.sh"
here=$LABS/12-network-boot
"$here/server.sh" start
trap '"$here/server.sh" stop' EXIT
"$here/run.sh" | tr -d '\r' | grep -vE '^\s*$|Hash'
grep 'written by the board' "$OUT/netboot/rootfs/root/proof"
echo "lab 12: OK"
