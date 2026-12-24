#!/bin/sh
# test.sh - lab 06, run as root inside the virtual machine by vm-test.sh.
set -e
insmod hello.ko name=board count=2
rmmod hello
dmesg | grep 'hello:'
[ "$(dmesg | grep -c 'hello, board')" = 2 ]
! insmod hello.ko count=11 2>/dev/null     # refused by hello_init()

insmod labdev.ko
ls -l /dev/labdev
./labtest
echo "from the shell" >/dev/labdev
[ "$(cat /sys/class/misc/labdev/stored)" = 15 ]
[ "$(head -n 1 /dev/labdev)" = "from the shell" ]
rmmod labdev
[ ! -e /dev/labdev ]
echo "lab 06: OK"
