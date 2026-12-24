#!/bin/sh
# test.sh - lab 09, run inside the virtual machine by vm-test.sh.
set -e
[ "$(cat /proc/1/comm)" = init ]
mount | grep -q 'devtmpfs on /dev'
ip -4 addr show eth0 | grep inet          # address from the DHCP server of QEMU
cat /run/resolv.conf
ps | grep -v '\['
free -k
echo "lab 09: OK"
