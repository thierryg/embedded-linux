# Labs 13 to 15: Flash, Device Tree, Buses {#ch-labs-hardware}

These labs use simulated devices: the kernel contains drivers made for testing, `mtdram`, `nandsim`, `i2c-stub`, and `gpio-sim`. The programs and commands are those of real hardware.

## Lab 13: Raw Flash, UBI, and Overlay {#lab-13}

**Goal.** Use JFFS2 on NOR, then UBI, SquashFS, and UBIFS on NAND; assemble the read-only system with a writable layer used in products.

**You need** labs 08 and 09. **Files.** `labs/13-flash/`: `build.sh` (images), `ubitool.c`, `test.sh`.

1. Load `mtdram`, a flash of 16 MB in RAM. Mount it with JFFS2, write a file, unmount, mount again.
2. Load `nandsim` with one bad block. Look at `/proc/mtd` and `/sys/class/mtd/`.
3. On the host, make a UBIFS image. Its parameters come from the geometry of the flash: `-m 2048 -e 126976 -c 200`.
4. Attach UBI, create a static volume for SquashFS and a dynamic one for UBIFS, and write the images.
5. Assemble them with overlayfs. Modify `/etc/hostname` and find the file in the upper layer.
6. Do a factory reset.

```{.sh include="13-flash/test.sh"}
```

```
bad blocks: 1
--- read-only root + writable data
factory settings
factory reset: delete the upper layer
/dev/ubiblock0_0          1.0M      1.0M         0 100% /mnt/ro
ubi0:data                13.0M     28.0K     13.0M   0% /mnt/rw
largest erase count: 2
lab 13: OK
```

The small program `ubitool.c` replaces two commands of `mtd-utils`, `ubiattach -O` and `ubiblock`, that BusyBox does not offer or in which it has a defect:

```{.c include="13-flash/ubitool.c"}
```

**Questions.** (1) Attach with offset 512 and mount the UBIFS image: which error? (2) A SquashFS file system is always 100% full. Is it a problem? (3) `build.sh` also creates `flash.ubi` with `ubinize`. When is this file preferable to `ubiupdatevol`?

**Answers.** (1) `LEB size mismatch`: see [the explanation](#sec-ubi). (2) No: it is read-only, its size is that of its content. (3) In the factory: a programmer writes one file on a blank flash, before any Linux runs.

## Lab 14: The Device Tree {#lab-14}

[]{.idx key="device tree!lab"}**Goal.** Add devices to the board without modifying the kernel; write a driver that finds its resources in the tree.

**You need** labs 08 and 09. **Files.** `labs/14-device-tree/`: `lab-overlay.dts`, `build-dtb.sh`, `labblink.c`, and the directory `gateway/`. Listings in chapters [13](#sec-dt-overlays) and [28](#sec-platform-driver).

1. Extract the tree of the machine and find in `virt.dts` the UART, the GPIO controller, and `chosen`.
2. Write an overlay with a LED and a button. Compile and apply it. Start with `-dtb`.
3. On the board, look for the nodes in `/proc/device-tree`, the LED in `/sys/class/leds`, and the button in `/proc/bus/input/devices`.
4. Write the platform driver of the third node, with `devm_` functions.
5. Remove the module and verify in `/sys/kernel/debug/gpio` that the line is free.
6. Without a board nor QEMU, `make gateway` compiles, merges, and checks the complete example of [chapter 13](#sec-dt-syntax). Read the files, then make mistakes in them.

```
$ make check
lab,blinker
00000000  00 00 00 c8                                       |....|
[heartbeat]
N: Name="lab-buttons"
alias:          of:N*T*Clab,blinker
[    3.669327] labblink blinker: blinking every 200 ms
toggles after one second: 11
 gpio-4   (                    |lab:green:status    ) out lo
 gpio-5   (                    |OK                  ) in  lo IRQ ACTIVE LOW
 gpio-6   (                    |out                 ) out hi
lab 14: OK
```

**Questions.** (1) `period-ms` is 200, that is 0xc8. Why are the bytes `00 00 00 c8`, although the processor is little-endian? (2) Who would load the module automatically if it were in `/lib/modules`? (3) Remove `out-gpios` from the overlay. What does the driver say?

**Answers.** (1) The device tree is always big-endian; `device_property_read_u32()` converts. (2) mdev or udev, by comparing the `MODALIAS` of the device with the alias of the module. (3) `error -ENOENT: no output GPIO`, printed by `dev_err_probe()`.

## Lab 15: GPIO, I2C, and SPI {#lab-15}

**Goal.** Access three kinds of lines from user space, and know when to leave them to the kernel.

**You need** labs 08, 09, and 14 (for the script that extracts the tree). **Files.** `labs/15-gpio-i2c-spi/`: `i2ctemp.c`, `spixfer.c`, `gpiowatch.c`, `spi-overlay.dts`. Listings in [chapter 27](#ch-userspace-io).

**I2C.** `i2c-stub` simulates a chip whose registers are in memory. Put 21.5 degrees in register 0 of a false LM75, in the format of its data sheet (0x1580), then read it with your program. Then attach the kernel driver `lm75`:

```
temperature: 21.5 degrees Celsius (SMBus)
21500
i2ctemp: I2C_SLAVE: Device or resource busy
refused: the driver owns the device
```

The driver gives millidegrees in `/sys/class/hwmon`, and the kernel protects its device against the program.

**SPI.** The virtual machine has no SPI controller. The overlay creates one with four GPIO lines (`spi-gpio`), and `spidev` gives access to it. Nothing is connected: MISO reads zero.

```
mode 3, at most 50000 Hz
sent 9f, received 00
```

On a board, connect MOSI to MISO with a wire: you must receive what you send. This *loopback* test verifies pins, clock, and driver at the same time.

**GPIO.** `gpio-sim` creates a chip of 8 lines through configfs. The program drives line 1 and waits for edges on line 2, which the script simulates:

```
gpiochip1 [gpio-sim.0:node0], 8 lines
rising edge at 4.742684688 s
falling edge at 5.756997568 s
```

```{.sh include="15-gpio-i2c-spi/test.sh"}
```

**Questions.** (1) Why does the script write `0x8015` to obtain `0x1580`? (2) The times of the edges come from the kernel. What is the advantage over calling `clock_gettime()` after `poll()`?

**Answers.** (1) An SMBus word is transmitted low byte first, and the LM75 sends the high byte first. (2) They are taken in the interrupt handler, before the delays of scheduling.
