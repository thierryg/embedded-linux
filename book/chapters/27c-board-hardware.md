# Driving the Hardware of a Board {#ch-board-hardware}

The system starts and gives a prompt. This chapter follows the devices of a real board, from the simplest to the one that needs a driver: look at what the kernel found, drive a pin and an LED, load a module for a USB device, enable an I²C bus, and connect to it a device the kernel does not know. It ends with the move of the whole system to the SD card. The theory of drivers is in [chapter 28](#ch-drivers), that of the device tree in [chapter 13](#ch-device-tree).

## Taking an inventory {#sec-hw-inventory}

```
# cat /proc/cpuinfo /proc/meminfo /proc/iomem /proc/interrupts
# cat /proc/partitions /proc/devices /proc/filesystems
# cat /sys/firmware/devicetree/base/model; echo
# ls /sys/bus /sys/class
# cat /sys/bus/mmc/devices/mmc0:*/{name,date,serial,preferred_erase_size}
# for z in /sys/class/thermal/thermal_zone*; do echo $(cat $z/type) $(cat $z/temp); done
```

Everything in `/sys/devices` is one directory per device, in the place where it is physically connected; `/sys/bus` and `/sys/class` contain only links to it, sorted by bus and by function. `preferred_erase_size` of an SD card (often 4 MiB) is the unit on which partitions should be aligned.

A device that should be there and is not has two possible explanations: no description (nothing in `/sys/firmware/devicetree`, or `status = "disabled"`), or no driver. This shows the devices waiting for something, with the reason:

```
# mount -t debugfs none /sys/kernel/debug
# cat /sys/kernel/debug/devices_deferred
```

## Your own device tree {#sec-hw-dts}

Do not modify the file of the board: the next version of the kernel would conflict with your changes. Create one that includes it:

```dts
// arch/arm/boot/dts/ti/omap/am335x-boneblack-custom.dts
/dts-v1/;
#include "am335x-boneblack.dts"

/ {
	model = "BeagleBone Black media player";
};
```

Add `am335x-boneblack-custom.dtb` to the `Makefile` of the directory, then `make dtbs`. Commit it on a branch: with uncommitted changes, the version of the kernel ends with `-dirty`, and the modules installed in `/lib/modules/6.6.30/` are no longer found. This is the first cause of `modprobe: module not found` on a board under development.

## A pin of the connector {#sec-hw-gpio}

Three numberings coexist, and most errors come from there: that of the **connector** (`P9_12`), that of the **SoC** (`GPIO1_28`: bank 1, line 28), and that of **Linux**, in which the order of `gpiochip0`, `gpiochip1`… is the order of discovery, not that of the documentation.

Board | Pin | SoC | Global number (sysfs, old)
---|---|---|---
BeagleBone Black | P9 pin 12 | `GPIO1_28` | 540
STM32MP157-DK1 | CN14, D6 | `PE1` | 577
FRDM i.MX93 | Expansion connector | `GPIO2_IO21` | 533
BeaglePlay | mikroBUS INT | `GPIO1_9` | 640

: One free line per board {#tbl-hw-gpio}

The global numbers begin at 512 and depend on the order of discovery: with another kernel they change. This is one of the reasons why the sysfs interface is deprecated; it requires `CONFIG_EXPERT` to be enabled. Programs name the chip and the line, or better the *name* of the line:

```
# gpiodetect
# gpioinfo | grep -i p9_12
# gpioget --chip gpiochip0 28
# gpiomon --chip gpiochip0 --edges both 28
# gpioset --chip gpiochip0 28=1                # holds the line as long as it runs
```

These are the options of libgpiod 2; version 1 did not use `--chip`. The names come from the property `gpio-line-names` of the device tree. A line used by a driver is refused with *Device or resource busy*, and `/sys/kernel/debug/gpio` tells which one uses it.

**Never connect a voltage above that of the bank** (3.3 V on these boards, 1.8 V on many others), and never connect an output directly to the ground or to the power supply.

## LEDs {#sec-hw-leds}

An LED declared in the device tree is not a GPIO for the user, but an object with *triggers*: it can follow the processor, the network, the card, without any program.

```
# cd /sys/class/leds/beaglebone:green:usr0; cat trigger
# echo none > trigger; echo 1 > brightness
# echo timer > trigger; echo 100 > delay_on; echo 900 > delay_off
# echo mmc0 > trigger
```

`CONFIG_LEDS_GPIO` and the triggers must be enabled. For a product, `linux,default-trigger = "heartbeat"` in the device tree gives a proof of life visible before any program starts.

## A USB device: modules in the kernel {#sec-hw-usb}

Connect a USB audio adapter. `lsusb` sees it (the bus works), but no sound card exists: no driver.

```
# lsusb
Bus 001 Device 003: ID 0d8c:0014
# cat /sys/bus/usb/devices/1-1/product
USB Audio Device
```

The driver for the USB audio class is in the kernel, as a module:

```
$ make modules && make INSTALL_MOD_PATH=$ROOTFS modules_install
# modprobe snd-usb-audio
# cat /proc/asound/cards
```

### Who loads the module? {#sec-hw-modalias}

Nobody should write `modprobe` in a startup script for a device that can be detected. The kernel describes each new device with a string, the [MODALIAS]{.idx}; each module declares the strings that it supports, and `depmod` makes an index of them.

```
# cat /sys/bus/usb/devices/1-1:1.0/modalias
usb:v0D8Cp0014d0100dc00dsc00dp00ic01isc01ip00in00
# modprobe "$(cat /sys/bus/usb/devices/1-1:1.0/modalias)"
```

```{.seq caption="From the connection to the loaded driver" #fig-modalias}
participants: Kernel, udevd or mdev, modprobe, Module
Kernel: detects the device, reads its descriptors
Kernel -> udevd or mdev: event add, MODALIAS=usb:v0D8Cp0014…
udevd or mdev -> modprobe: the string
modprobe: looks in modules.alias
modprobe -> Module: loads it and its dependencies
Module -> Kernel: probe(), creates /dev/snd/…
Kernel -> udevd or mdev: event for the new node: rights, links
```

Devices present before the start of the manager (*coldplug*) are replayed: `udevadm trigger` with udev, `mdev -s` followed by a loop on the `modalias` files with BusyBox:

```
find /sys/devices -name modalias -exec sort -u {} + | xargs -r modprobe -ab 2>/dev/null
```

`/etc/mdev.conf` needs the line `$MODALIAS=.* root:root 660 @modprobe -b "$MODALIAS"` for the devices connected later.

### The tools of the modules {#sec-hw-modtools}

Command | Use
---|---
`modinfo -F parm snd-usb-audio` | Parameters, license, dependencies, aliases
`lsmod` | Loaded modules, size, who uses them
`insmod ./file.ko` | Loads one file, without dependencies
`modprobe name`, `modprobe -r name` | Loads or removes, with the dependencies of `modules.dep`
`depmod -b $ROOTFS 7.3.11` | Rebuilds the indexes for the target, on the host
`cat /sys/module/usbcore/parameters/autosuspend` | Value of a parameter

: Modules: everyday commands {#tbl-hw-modtools}

A parameter is given on the command line of `modprobe`, in `/etc/modprobe.d/*.conf` (`options usbcore autosuspend=5`), or, for a driver built into the kernel, on the kernel command line: `usbcore.autosuspend=5`.

### Kernel driver or user space? {#sec-hw-uspace}

`i2c-dev`, `spidev`, UIO and libusb let a program drive a device directly. This is acceptable for a test, a unique device, or a component without any standard function. In the other cases, use a kernel driver, because with the program: nobody arbitrates between two users, there is no interrupt for an I²C device, no power management, and no *standard interface*. A temperature sensor driven by the kernel appears in `hwmon` or `iio`, and all existing tools can read it.

Before you buy a component, look for its driver: `git grep "vendor,component"` in the kernel sources. A driver in the mainline kernel is maintained by others for years; one supplied as an archive by the manufacturer, for one old kernel, is a debt that you take on.

## An I²C bus: status and pins {#sec-hw-i2c}

An I²C bus detects nothing by itself. Let us connect a *nunchuk*, a joystick with two buttons and an accelerometer, which costs little and speaks I²C at 3.3 V, at address 0x52.

First, which buses exist? The numbers of Linux do not always follow those of the documentation, so compare the *addresses*:

```
# i2cdetect -l
# ls -l /sys/bus/i2c/devices/                # …/44e0b000.i2c/i2c-0, …/4819c000.i2c/i2c-2
```

On the BeagleBone, I2C1 (`0x4802a000`) is missing: its node exists in the file of the SoC with `status = "disabled"`. Enabling it is not sufficient: `i2cdetect -r 1` then fails with timeouts, because the pins of the connector are still connected to another function inside the chip. The [pin multiplexing]{.idx} must be described too:

```dts
&am33xx_pinmux {
	i2c1_pins: i2c1-pins {
		pinctrl-single,pins = <
			AM33XX_PADCONF(AM335X_PIN_SPI0_CS0, PIN_INPUT_PULLUP, MUX_MODE2) /* SCL, P9_17 */
			AM33XX_PADCONF(AM335X_PIN_SPI0_D1, PIN_INPUT_PULLUP, MUX_MODE2)  /* SDA, P9_18 */
		>;
	};
};

&i2c1 {
	pinctrl-names = "default";
	pinctrl-0 = <&i2c1_pins>;
	clock-frequency = <100000>;
	status = "okay";

	joystick@52 {
		compatible = "nintendo,nunchuk";
		reg = <0x52>;
	};
};
```

An I²C line is always an *input*, even for SCL, because its state is read again; the pull-up resistors inside the SoC are weak, and sufficient only for short wires at 100 kHz.

Board | Bus | Address | Pins
---|---|---|---
BeagleBone Black | I2C1 | `0x4802a000` | P9 17 (SCL), 18 (SDA)
STM32MP157-DK1 | I2C5 | `0x40015000` | Arduino connector
FRDM i.MX93 | LPI2C4 | `0x42540000` | Expansion connector 3 and 5
BeaglePlay | I2C3 | — | mikroBUS

: The I²C bus used for the nunchuk {#tbl-hw-i2c}

```
# i2cdetect -r -y 1
50: -- -- 52 -- -- -- -- -- -- -- -- -- -- -- -- --
```

`52` is a device that answers without a driver; `UU` (*in use*) an address reserved by a driver, which the tool does not disturb. `i2cdetect` sends real transactions: on a bus with a power controller, do not scan the entire range in production.

## A driver outside the kernel {#sec-hw-module}

The driver of the nunchuk connected directly is not in the kernel (that of the Wii controller is). It is compiled as an external module:

```
$ make -C $KERNEL_DIR M=$PWD ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf-
$ make -C $KERNEL_DIR M=$PWD INSTALL_MOD_PATH=$ROOTFS modules_install      # …/updates/
# modprobe nunchuk
nunchuk: loading out-of-tree module taints kernel.
```

If the module is loaded and nothing else appears, `probe()` was not called: no device has the right `compatible`. Compare the two sides:

```
# ls -l /sys/bus/i2c/drivers/nunchuk/                  # should contain a link 1-0052
# cat /sys/bus/i2c/devices/1-0052/of_node/compatible; echo
$ modinfo nunchuk.ko | grep alias
```

Once the device is bound, the joystick is an ordinary input device. `evtest` displays the events, and every program that knows the input interface can use it:

```
# evtest /dev/input/event0
```

The number changes with the order of discovery: a program looks for the *name* in `/sys/class/input/event*/device/name`, or uses a link created by udev in `/dev/input/by-path/`. [Lab 22](#lab-22) has a program that makes exactly this mistake.

If the property `compatible` is yours, document it: a YAML file in `Documentation/devicetree/bindings/`, checked by `make dt_binding_check` and `make dtbs_check` ([section](#sec-dt-check)). A vendor prefix must exist in `vendor-prefixes.yaml`.

## Leaving the network: the system on the card {#sec-hw-storage}

The NFS root was convenient for development. The product has a read-only system, a partition for the data, and nothing in the log that wears out the memory:

Partition | Content | File system
---|---|---
1 | Boot loader, kernel, device tree | What the ROM and U-Boot read
2 | Root | SquashFS, read-only
3 | Data | ext4, journaled
— | `/tmp`, `/run`, `/var/log` | tmpfs, in memory

: Division of the card {#tbl-hw-partitions}

```
$ mksquashfs $ROOTFS rootfs.squashfs -all-root -noappend
$ sudo dd if=rootfs.squashfs of=/dev/mmcblk0p2 bs=1M conv=fdatasync
$ sudo mkfs.ext4 -L data -E nodiscard /dev/mmcblk0p3
```

`-all-root` is essential: the files belong to your user on the PC. `-E nodiscard` skips the *discard* command sent to the whole card: it saves minutes on some cards, but this command tells the card that its blocks are free, so keep it in production.

In the startup script, or in `/etc/fstab`:

```
LABEL=data  /data     ext4   noatime,nodev,nosuid,errors=remount-ro  0 2
tmpfs       /var/log  tmpfs  size=8M,nodev,nosuid,noexec,mode=0755   0 0
```

BusyBox `mount` understands `LABEL=` if `FEATURE_MOUNT_LABEL` is enabled. Always give a size to a tmpfs: the default is half of the memory.

The kernel must have `CONFIG_SQUASHFS`, `CONFIG_EXT4_FS` and the driver of the card **built in**. It discovers the card in parallel with the rest of the boot, and must wait for it:

```
=> setenv bootargs console=ttySTM0,115200 root=/dev/mmcblk0p2 ro rootfstype=squashfs rootwait
=> setenv bootcmd_net ${bootcmd}                 # to be able to return
=> setenv load_mmc 'load mmc 0:4 ${kernel_addr_r} zImage; load mmc 0:4 ${fdt_addr_r} board.dtb'
=> setenv bootcmd 'run load_mmc; bootz ${kernel_addr_r} - ${fdt_addr_r}'
```

The number of `mmcblk` is not that of U-Boot: with the aliases of the device tree it is stable, without them it depends on the order of discovery. `root=PARTUUID=…` or `root=PARTLABEL=rootfs` avoids the question.

::: exercises
1. Put a button between a GPIO and the ground, with the internal pull-up resistor. Declare it with `gpio-keys` in the device tree instead of reading it with libgpiod. What does the application gain?
2. Remove `pinctrl-0` from the node of the bus and observe the error of `i2cdetect -r`. What would you see with an oscilloscope?
3. Fill the data partition completely. Which services stop, and what should each of them do?
:::
