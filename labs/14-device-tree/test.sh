#!/bin/sh
# test.sh - lab 14, run inside the virtual machine by vm-test.sh.
set -e
echo "--- the nodes added by the overlay"
ls /proc/device-tree/blinker
tr '\0' '\n' </proc/device-tree/blinker/compatible
hexdump -C /proc/device-tree/blinker/period-ms    # big-endian, always

echo "--- standard drivers"
cat /sys/class/leds/lab:green:status/trigger | tr ' ' '\n' | grep '\['
grep -A 4 lab-buttons /proc/bus/input/devices

echo "--- our driver, loaded by its alias"
modinfo labblink.ko | grep alias
insmod labblink.ko
dmesg | grep labblink
sleep 1
n=$(cat /sys/bus/platform/devices/blinker/toggles)
echo "toggles after one second: $n"
[ "$n" -ge 5 ]
mount -t debugfs debugfs /sys/kernel/debug
grep -E 'gpio-.*(status|OK|out)' /sys/kernel/debug/gpio
rmmod labblink
echo "lab 14: OK"
