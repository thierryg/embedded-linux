#!/bin/sh
# test.sh - lab 15, run inside the virtual machine by vm-test.sh.
set -e
echo "--- I2C: a simulated LM75 at address 0x48"
modprobe i2c-stub chip_addr=0x48
bus=$(grep -l 'SMBus stub' /sys/bus/i2c/devices/i2c-*/name | sed 's/.*i2c-\([0-9]*\).*/\1/')
# Register 0 = 0x1580: 21.5 degrees. SMBus words are little-endian.
i2cset -y "$bus" 0x48 0 0x8015 w
i2cdetect -y "$bus" 2>/dev/null | grep '^40'
./i2ctemp "/dev/i2c-$bus" 0x48
# The proper way: a kernel driver, and a value in sysfs for every program.
modprobe lm75
echo lm75 0x48 >"/sys/bus/i2c/devices/i2c-$bus/new_device"
cat /sys/class/hwmon/hwmon*/temp1_input
./i2ctemp "/dev/i2c-$bus" 0x48 || echo "refused: the driver owns the device"

echo "--- SPI: spi-gpio + spidev"
./spixfer /dev/spidev0.0 3 50000 0x9f 0 0

echo "--- GPIO: a simulated chip with 8 lines"
modprobe gpio-sim
mount -t configfs configfs /sys/kernel/config
sim=/sys/kernel/config/gpio-sim/lab
mkdir -p $sim/bank0
echo 8 >$sim/bank0/num_lines
echo 1 >$sim/live
chip=$(cat $sim/bank0/chip_name)
pull=/sys/devices/platform/$(cat $sim/dev_name)/$chip/sim_gpio2/pull
./gpiowatch "/dev/$chip" 1 2 2 >/tmp/gpio.log & pid=$!
sleep 1
echo "output line 1 = $(cat "/sys/devices/platform/$(cat $sim/dev_name)/$chip/sim_gpio1/value")"
echo pull-up >"$pull"; sleep 1; echo pull-down >"$pull"
wait $pid
cat /tmp/gpio.log
grep -q rising /tmp/gpio.log && grep -q falling /tmp/gpio.log
echo "lab 15: OK"
