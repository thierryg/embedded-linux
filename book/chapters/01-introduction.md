# What Is Embedded Linux? {#ch-introduction}

An [embedded system]{.idx} is a computer that is part of something else: a router, a car, a coffee machine, a pump, a
camera. The user sees the function, not the computer. *Embedded Linux* is not a different Linux. It is the same kernel
and mostly the same programs as on a server, but selected, configured, and assembled for one device.

Everything specific about it comes from one difference: on a PC, you install a distribution made by others; on an
embedded device, **you make the distribution**. You choose the boot loader, the kernel version and its options, the C
library, the programs, the file system, and the way it will be updated ten years from now.

![The four components of an embedded Linux system, and the tool that builds them](figures/ch01-components.pdf){#fig-components width=95%}

## The constraints of embedded systems {#sec-constraints}

Constraint | Typical situation | Consequence for the software
---|---|---
Cost | One euro on 100,000 devices is 100,000 euros | Memory and CPU are sized to the need, not above it
Memory | 64 MB to 1 GB of RAM; 8 MB to 8 GB of flash | Choice of C library, programs, file systems
Storage | Flash memory, NOR, NAND, or eMMC | It wears out; power can fail during a write
Processor | Arm, RISC-V, MIPS, PowerPC, x86; sometimes without MMU | Cross-compilation
Time | A deadline of 1 ms, or of 20 µs | Preemption, priorities, or a separate microcontroller
Buses | I2C, SPI, CAN, UART, GPIO | Drivers and a hardware description
Power | A battery, no fan | Clock scaling, sleep states
Interface | A screen, two LEDs and a button, or nothing | Remote diagnosis, a console for the developer
Lifetime | 10 to 20 years | Reproducible builds, security updates

: What makes embedded development different {#tbl-constraints}

The 2010 course gave two typical systems: 4 MB of flash with 8 to 16 MB of RAM, and 32 MB of flash with 64 to 128 MB of
RAM. The first class now belongs to microcontrollers running a small real-time kernel. The second is still found in
low-cost network devices.

## What Linux requires {#sec-linux-needs}

- **A 32-bit or 64-bit processor.** Linux never ran in its standard form on 8-bit or 16-bit processors.
- **Preferably a memory management unit.** The [MMU]{.idx} gives each process its own address space and separates the
  user from the kernel. Linux can also run without it ([uClinux]{.idx}, merged in the 2.5 series), on some Cortex-M
  processors for example, but then there is no `fork()`, no protection between processes, and no growing stack.
- **Enough RAM.** The minimum depends on the kernel version and its options. The complete kernel of [lab 08](#lab-08)
  is a 12 MB image; with BusyBox it runs in the 256 MB of the virtual board and would run in much less. Below 32 MB,
  every option has to be examined. Below 8 MB, choose another system.
- **Storage** for the kernel (2 to 12 MB) and the root file system (from 1 MB).
- **A root file system.** The kernel alone does nothing visible: its last action at boot is to start a program.

::: history
The course gave 4 MB of RAM and 2 MB of ROM as the strict minimum, with 8 MB and 4 MB recommended. This was true for Linux
2.4 and early 2.6. The kernel has grown since; the 7.3 kernel of the labs, although reduced to what they need, occupies
almost 9 MB for its code alone.
:::

### Linux and real time

Linux was designed for throughput, not for guaranteed delays. In 2010 a separate patch, [PREEMPT_RT]{.idx}, or a second
kernel under Linux, [Xenomai]{.idx}, was needed for short deadlines. The last important part of the patch was merged in
Linux 6.12, and `CONFIG_PREEMPT_RT` is now an ordinary option on x86, arm64, and RISC-V.
[Chapter 29](#ch-realtime) explains what it gives, and what it does not.

### Linux and the GPL

The kernel is distributed under the GNU General Public License, version 2. A company that ships a device ships a copy
of the kernel, and must give its customers the corresponding source code. Applications that only use system calls are
not affected. Kernel modules are the difficult case. [Chapter 34](#ch-licenses) covers this subject, which must be
studied *before* the first delivery.

## Why choose Linux {#sec-why-linux}

- **Independence.** No single vendor can stop the product, raise the price, or refuse a correction.
- **Portability.** The same kernel supports dozens of architectures; applications written for POSIX move from one board
  to another with a new compilation.
- **Time to market.** Network protocols, file systems, USB, Bluetooth, graphics, and drivers already exist.
- **Cost.** No license fee per device. The work is not free, however: integration, maintenance, and compliance cost time.
- **Community.** Problems have usually been met, and often solved, by someone else.
- **Skills.** Every developer who knows Linux on a PC already knows most of the system.

When *not* to choose it: a device that must run for years on a coin cell, start in 10 ms, cost less than one euro, or be
certified at the highest safety levels is the domain of microcontrollers and real-time kernels such as Zephyr or
FreeRTOS. Many products use both: a processor under Linux for the network and the interface, and a microcontroller, on
the same chip or not, for the control loop.

## Ready-made, commercial, or your own? {#sec-distributions}

Approach | Examples | For whom
---|---|---
Build system | Buildroot, Yocto/OpenEmbedded, OpenWrt | Products: everything is chosen and reproducible
Binary distribution | Debian, Ubuntu, Alpine, Fedora | Prototypes, small series, powerful boards
From source by hand | Linux From Scratch, the labs of this book | Learning
Vendor kit (BSP) | Supplied by the chip maker | Starting point; often old kernel branches
Commercial support | Wind River, Siemens (formerly Mentor), Canonical, Red Hat, consulting companies | Long maintenance, certification

: Where an embedded Linux system can come from {#tbl-distributions}

::: history
The list of commercial distributions of 2010 shows how the market moved. BlueCat, Cadenux, ELinOS, Metrowerks and
MontaVista sold their own Linux, each with its tools. Most have disappeared from the market or changed business; the
common base became Yocto and Buildroot, free of charge, and what companies sell is support. Denx is still active: it
maintains U-Boot.
:::

## A short history {#sec-history}

Date | Event
---|---
1969–1973 | Unix is written at Bell Labs, then rewritten in C
September 1983 | Richard Stallman announces the GNU project
August 1991 | Linus Torvalds announces his kernel
February 1992 | Linux is distributed under the GPL: a complete free system becomes possible
1999 | BusyBox (created by Bruce Perens in 1995 for Debian's boot floppies) is taken over by Erik Andersen for embedded systems
2000 | U-Boot's ancestor PPCBoot is published by Wolfgang Denk
2001 | Buildroot is started by the developers of uClibc
2003 | OpenEmbedded; first Linux-based routers with replaceable firmware, which lead to OpenWrt (2004)
2005 | Git is written for the development of the kernel
2010 | The Yocto Project; tablets and telephones make Arm the main Linux platform
2011–2013 | The Arm port of the kernel moves to the device tree
2024 | PREEMPT_RT is merged in the main kernel

: Dates that matter for embedded Linux {#tbl-history}

::: history
The workshop put the birth of C, the rewriting of Unix, and the arrival of Richard Stallman at MIT in one line dated 1971,
and wrote that the GNU system was "released" in January 1985. In 1985 Stallman published the GNU *Manifesto*; the system had
no kernel, which is precisely why Linux could take that place in 1992.
:::

::: exercises
1. Take a device you own that runs Linux (router, television, camera). Find its kernel version, its licenses page, and
   the offer of source code. Is the source complete?
2. For a product of your choice, fill in [the table of constraints](#tbl-constraints) with numbers.
3. List the parts of that product which could run on a microcontroller, and those which could not.
:::
