# Hardware from User Space {#ch-userspace-io}

Many devices do not need a kernel driver of your own. The kernel has generic interfaces that let a program use a bus or a line. They are ideal for a prototype and sufficient for slow devices without interrupts.

## First, look for a driver {#sec-existing-driver}

The kernel contains thousands of drivers, organized in subsystems with a standard interface:

Device | Subsystem | Interface
---|---|---
LED | leds | `/sys/class/leds/*/brightness`, `trigger`
Button | input, `gpio-keys` | `/dev/input/event*`
Temperature, voltage, fan | hwmon | `/sys/class/hwmon/hwmon*/temp1_input`
ADC, accelerometer, light | IIO | `/sys/bus/iio/devices/`, `/dev/iio:device*`
Clock | rtc | `/dev/rtc0`, `hwclock`
PWM, backlight | pwm, backlight | `/sys/class/pwm/`, `/sys/class/backlight/`
Serial port | tty | `/dev/ttyS*`, `termios`
CAN | SocketCAN | a network interface

: Subsystems for common devices {#tbl-subsystems}

Using them has a great advantage: the application does not depend on the component. If the sensor is replaced, only the device tree changes.

## ioctl {#sec-ioctl}

`read()` and `write()` move data. For everything else, such as changing the speed or reading the state, there is one general call:

```{.c}
int ioctl(int fd, unsigned long request, ... /* argument */);
```

[`ioctl()`]{.idx key="ioctl() requests"} avoids creating a new system call for each function of each device. The request is a number that contains the direction (`_IOR`, `_IOW`, `_IOWR`), the size of the argument, a letter chosen by the driver, and a serial number. A driver that does not
know a request answers `ENOTTY`, "inappropriate ioctl for device".

## GPIO {#sec-gpio}

A [GPIO]{.idx} (*general-purpose input/output*) is a line that the software reads or drives. The kernel presents each controller as `/dev/gpiochipN`. The tools of [libgpiod]{.idx} are practical:

```
$ gpiodetect
$ gpioinfo --chip gpiochip0
$ gpioget --chip gpiochip0 17
$ gpioset --chip gpiochip0 27=1
$ gpiomon --chip gpiochip0 17         # wait for edges
```

(These are the options of version 2; version 1 did not use `--chip`.) The program of the lab uses the interface of the kernel directly, without a library:

```{.c include="15-gpio-i2c-spi/gpiowatch.c"}
```

::: portability
The old interface `/sys/class/gpio/export` is deprecated: the numbers were global and changed between kernels, a line stayed configured after the death of the program, and fast edges were lost. Much documentation still uses it.
:::

Electrical precautions: 3.3 V or 1.8 V, never 5 V, on a SoC; a few milliamperes at most; a pull-up or pull-down resistor on every input.

## I2C {#sec-i2c}

On an I2C bus, the controller speaks to one device at a time by its 7-bit address. The driver `i2c-dev` gives access from user space.

```
# i2cdetect -l                     # list the buses
# i2cdetect -y 1                   # which addresses answer?
# i2cget -y 1 0x48 0x00 w
```

::: warning
`i2cdetect` sends commands to unknown devices. On the bus of a power supply or of an EEPROM, this can have consequences. Look at the schematic first. `UU` means that a driver of the kernel uses the address.
:::

```{.c include="15-gpio-i2c-spi/i2ctemp.c"}
```

::: history
The example of the workshop for the pcDuino called `ioctl(i2cHandle, I2C_TENBIT, 0)` then `I2C_SLAVE` with address 0x10. The first call is not necessary: 7-bit addresses are the default. To read a register, two separate calls, `write()` then `read()`, let another program use
the bus between them. `I2C_RDWR` sends both as one transaction.
:::

## SPI {#sec-spi}

[SPI]{.idx} has a clock (SCK), a line in each direction (MOSI, MISO), and a chip select per device. There is no address and no acknowledgment: if nobody answers, the controller reads zeros or ones without an error. The four *modes* combine the polarity and the phase of the clock (CPOL,
CPHA); the data sheet gives the right one.

`/dev/spidevB.C` appears if the device tree has a node for it. `spidev` refuses the string `"spidev"`: name the real component, as in the overlay of the lab.

```{.c include="15-gpio-i2c-spi/spixfer.c"}
```

::: history
The workshop *read* the mode with `SPI_IOC_RD_MODE` into a variable, then *wrote* it with `SPI_IOC_WR_MODE`, and read `SPI_IOC_RD_MAX_SPEED_HZ`: these calls check the current values but configure nothing. The requests are named from the point of view of the user: `WR` changes the setting.
:::

## When a kernel driver is necessary {#sec-need-driver}

- the device signals its events with an interrupt and the delay matters;
- several programs must share it;
- it transfers much data (DMA);
- it belongs to an existing subsystem, such as network, sound, or display;
- a wrong access could damage something: the kernel must control it.

::: exercises
1. Do [lab 15](#lab-15). Why does `i2ctemp` fail after the driver `lm75` is attached?
2. Change `gpiowatch` to filter bounces: ignore edges closer than 5 ms. Then use the kernel for it: `GPIO_V2_LINE_ATTR_ID_DEBOUNCE`.
:::
