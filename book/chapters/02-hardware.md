# The Hardware {#ch-hardware}

An embedded developer reads schematics and data sheets. This chapter gives the vocabulary: processor families, what is
inside a system on chip, memories, buses, and the connections needed to work on a board.

## Processor architectures {#sec-architectures}

An architecture is a contract between the hardware and the compiler: instructions, registers, memory model. A program
compiled for one does not run on another.

Architecture | Style | Where it is found | Prefix of the toolchain
---|---|---|---
x86, x86-64 | [CISC]{.idx} | PCs, industrial computers | `i686-`, `x86_64-`
Arm 32-bit | [RISC]{.idx} | Low-cost boards, older devices | `arm-…-gnueabihf-`
Arm 64-bit | RISC | Telephones, most new boards | `aarch64-`
RISC-V | RISC, open specification | A growing number of chips | `riscv64-`
MIPS | RISC | Routers; no new designs | `mips-`, `mipsel-`
PowerPC | RISC | Network, avionics, older industrial | `powerpc-`

: Processor architectures used with Linux {#tbl-architectures}

CISC (*complex instruction set computer*) processors have instructions of variable length that can combine a memory access
and a calculation. RISC (*reduced*) processors have simple instructions of regular length, and only load and store access
memory. The distinction explains the history more than the performance: internally, modern x86 processors translate
their instructions into RISC-like operations.

::: history
The workshop listed PowerPC among the CISC processors. It is a RISC architecture; the letters RISC are even part of the
full name, *Performance Optimization With Enhanced RISC – Performance Computing*.
:::

Two properties are worth checking in any data sheet:

- **[Endianness]{.idx}**: the order of bytes in memory. x86, and Arm and RISC-V under Linux, are little-endian; PowerPC
  and some MIPS systems are big-endian. Protocols and file formats must define their order; use `htonl()`, `le32toh()`
  and similar functions.
- **Floating point unit**: without it, calculations are emulated by library code, and the whole system must be compiled
  for this (*soft float*).

## The Arm family {#sec-arm}

Arm designs architectures and processor cores, and sells licenses; others make the chips. The names are confusing because
the architecture (ARMv7-A) and the core (Cortex-A8) have separate numbers.

Architecture | Examples of cores | Linux
---|---|---
ARMv4T, ARMv5TE | ARM7TDMI, ARM920T, ARM926EJ-S | Old products; `armel` ABI, no hardware floating point
ARMv6 | ARM1176 (first Raspberry Pi) | Still supported by the kernel
ARMv6-M, ARMv7-M, ARMv8-M | Cortex-M0 to M85 | Microcontrollers without MMU; not for standard Linux
ARMv7-A | Cortex-A5, A7, A8, A9, A15 | 32-bit Linux, `armhf` ABI
ARMv7-R, ARMv8-R | Cortex-R | Real time, safety; usually other systems
ARMv8-A | Cortex-A53, A55, A72, A76 | 64-bit Linux (`arm64`), 32-bit programs often possible
ARMv9-A | Cortex-A510, A720 | 64-bit Linux

: Arm architectures and cores {#tbl-arm}

The letter tells the use: **A** for applications (with an MMU: standard Linux), **R** for real time, **M** for
microcontrollers. The strengths of Arm are low power consumption and a large choice of chips. The weakness given in the
workshop, raw power, is no longer true: Arm cores are now used in servers.

## The system on chip {#sec-soc}

A [SoC]{.idx key="SoC (system on chip)"} (*system on chip*) puts on one die the processor cores and most of the controllers that a PC has on
its motherboard.

![A typical system on chip and the components around it](figures/ch02-soc.pdf){#fig-soc width=100%}

The workshop used a [pcDuino]{.idx}, a board built around the Allwinner A10: one Cortex-A8 core at 1 GHz, a Mali-400
graphics processor, 1 GB of RAM, 2 GB of flash, a microSD slot, HDMI, Ethernet, and headers compatible with Arduino boards.
A comparable board today has four 64-bit cores and costs less, but the block diagram is the same.

### Peripherals are memory

On Arm, RISC-V, and most other architectures there are no special input/output instructions: the registers of each
controller appear at fixed physical addresses. Writing 1 at the right address switches on a LED. The kernel maps these
addresses in its own space (`ioremap()`), and the [device tree](#ch-device-tree) tells it where they are. Only the kernel
can touch them; [chapter 27](#ch-userspace-io) shows how programs ask for it.

### Pin multiplexing

A SoC has more functions than pins. The same ball can be a GPIO, the clock of an SPI bus, or the receive line of a UART;
a register of the *pin controller* selects the function. When a bus is silent although its driver is loaded, the
configuration of the pins is the first suspect.

## Memories {#sec-memories}

Memory | Access | Erase unit | Use
---|---|---|---
SRAM | Byte, no initialization needed | – | First boot stage, inside the SoC (32 to 512 KB)
SDRAM (DDR3, DDR4, LPDDR4…) | Byte, after its controller is initialized | – | Main memory
[NOR flash]{.idx} | Read by byte, even execute in place | 4 to 256 KB | Boot loader, small systems (1 to 256 MB)
[NAND flash]{.idx} (raw) | Read and write by page (2 to 16 KB) | 128 KB to several MB | Large and cheap; has bad blocks, needs ECC
[eMMC]{.idx}, SD, UFS | Sectors, like a disk | Hidden | NAND with its own controller
EEPROM, FRAM | Byte | Byte | Serial number, calibration

: Memories of an embedded system {#tbl-memories}

Flash memory has two rules that a disk does not have. A bit can go from 1 to 0 by writing, but only an erase, on a whole
block, brings it back to 1. And each block supports a limited number of erase cycles: about 100,000 for NOR and SLC NAND,
a few thousand for MLC and TLC NAND. [Chapter 16](#ch-storage) is about the file systems that take this into account.

## Buses {#sec-buses}

Bus | Wires | Speed | Discovery | Typical devices
---|---|---|---|---
UART | 2 (+ flow control) | 115,200 bit/s | No | Console, GPS, modem
[I2C]{.idx} | 2, shared, 7-bit addresses | 100 kHz to 3.4 MHz | No | Sensors, clocks, EEPROM
[SPI]{.idx} | 3 + 1 per device | 1 to 100 MHz | No | Flash, ADC, small screens
CAN, CAN FD | 2, differential | 1 to 8 Mbit/s | No | Vehicles, machines
SDIO | 6 | Up to 208 MHz | Yes | SD cards, Wi-Fi
USB | 2 to 6 | Up to 10 Gbit/s and more | Yes | Everything external
PCI Express | 2 pairs per lane | Several Gbit/s per lane | Yes | NVMe, network, accelerators

: Common buses {#tbl-buses}

The column *Discovery* is essential. The kernel can ask a USB or PCI device who it is. It cannot ask an I2C sensor: the
kernel must be told that it exists, on which bus, and at which address. This is the purpose of the device tree.

## Working on a board {#sec-board-setup}

Three connections make a comfortable setup: a **serial console**, a **network cable**, and a way to **cut the power** from a
script.

The serial console is the first to get and the last to lose: it shows the messages of the boot loader and of the kernel
before the screen or the network work. Use a USB adapter **at the voltage of the board**, normally 3.3 V or 1.8 V. The RS-232
levels of an old PC port, up to ±12 V, destroy the inputs of a SoC. Connect ground first, then cross transmit and
receive.

```
$ ls /dev/ttyUSB*
$ picocom -b 115200 /dev/ttyUSB0          # leave with Ctrl+A, Ctrl+X
```

`tio`, `minicom`, and `screen /dev/ttyUSB0 115200` do the same work. Access to the port requires membership of the group
`dialout` (Debian, Fedora) or `uucp` (Gentoo).

A [JTAG]{.idx} probe is needed only to write the very first boot loader in a blank flash without another method, or to debug
code that runs before the console.

::: exercises
1. Find the reference manual of a SoC you use. At which physical address is its first UART?
2. Which pins of a Raspberry Pi header can be both GPIO and SPI?
3. A NAND chip has blocks of 128 KB that support 10,000 erasures. A program rewrites one 4 KB file in place every second,
   without wear leveling. How long does the block live? And with wear leveling over 1,000 blocks?
:::
