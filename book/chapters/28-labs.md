# How to Use the Labs {#ch-labs}

The labs build, piece by piece, the system described in the previous parts. Labs 00 to 20 run in QEMU; the last two need only a PC. Their directories, in `labs/`, contain complete solutions: the sources are documented, and `make check` proves that they work. The best way to learn is
nevertheless to read the statement, try alone, and compare.

## The plan {#sec-labs-plan}

![Dependencies between the labs](figures/ch28-labs.pdf){#fig-labs width=100%}

Lab | Subject | Read first | Duration
---|---|---|---
[00](#lab-00) | The 2010 system with current versions | 12, 19 | 1 h + build
[01](#lab-01) | Processes | 24 | 1 h 30
[02](#lab-02) | Threads | 25 | 1 h 30
[03](#lab-03) | Signals | 26 | 1 h
[04](#lab-04) | Pipes | 26 | 1 h
[05](#lab-05) | System V IPC | 26 | 1 h 30
[06](#lab-06) | A kernel module | 28 | 3 h
[07](#lab-07) | Toolchains and C libraries compared | 4, 5 | 1 h
[08](#lab-08) | A minimal kernel | 12 | 2 h
[09](#lab-09) | A BusyBox root file system | 14, 15 | 2 h
[10](#lab-10) | U-Boot and signed images | 6, 9 | 2 h
[11](#lab-11) | Buildroot with your own packages | 19 | 2 h + build
[12](#lab-12) | Network boot | 18 | 2 h
[13](#lab-13) | Raw flash, UBI, and overlay | 16 | 2 h
[14](#lab-14) | The device tree | 13, 28 | 2 h
[15](#lab-15) | GPIO, I2C, and SPI | 27 | 2 h
[16](#lab-16) | A Debian root file system | 22 | 1 h
[17](#lab-17) | Latency with PREEMPT_RT | 29 | 1 h
[18](#lab-18) | The complete chain: U-Boot, Linux, uClibc-ng, BusyBox | 9, 19 | 1 h 30
[19](#lab-19) | The U-Boot environment, from the factory to Linux | 10, 11 | 2 h
[20](#lab-20) | MBR, GPT, UEFI, and U-Boot on a PC | 8 | 2 h
[21](#lab-21) | Keys, signatures, and confinement | 40 to 45 | 3 h
[22](#lab-22) | Integration and bug hunt | 38, 39 | 2 h

: The labs, the chapters to read before, and the time for a student {#tbl-labs}

Labs 01 to 06 are the six case studies announced by the workshop of 2013; labs 00, 08, 09, and 11 develop the work proposed by the course of 2010.

## Preparation {#sec-labs-setup}

Either install the packages:

```
$ make deps
```

or use the container, which contains everything and leaves the PC unchanged:

```
$ make -C labs env
$ docker run --rm -it -v "$PWD:/book" -v embedded-lab:/work embedded-lab
```

Then build the base used by most labs, the kernel, the root file system, and U-Boot (a few minutes on a fast PC), and test everything:

```
$ make -C labs board
$ make -C labs check-user check-host check-board
```

- `labs/env.sh` contains the versions, the directories, and a few functions. Archives are checked against `labs/sha256sums`.
- `LAB_WORK` (default `~/embedded-lab`) receives downloads and builds. Plan 25 GB if you do lab 11.
- `labs/common/run-qemu.sh` starts the board; `labs/common/vm-test.sh` starts it with a test script and gives its result back.

```{.sh include="common/vm-test.sh"}
```

::: note
**On a real board** the steps are the same. Change `ARCH` and `CROSS_COMPILE`, take the defconfig and the device tree of the board, and replace QEMU by an SD card, the network, and the serial console.
:::
