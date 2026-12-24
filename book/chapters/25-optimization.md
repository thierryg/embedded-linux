# Size, Boot Time, and Power {#ch-optimization}

Rule for this whole chapter: **measure, change one thing, measure again**.

## Size {#sec-size}

**Kernel.** Start from `allnoconfig` and add. The 13 MB image of the labs contains five file systems, flash, GPIO, I2C, SPI, tracing, and NFS. `scripts/bloat-o-meter old/vmlinux new/vmlinux` compares two builds, `nm --size-sort` finds large symbols. Options with a great effect:
`CONFIG_CC_OPTIMIZE_FOR_SIZE`, `CONFIG_KALLSYMS`, `CONFIG_FTRACE`, `CONFIG_PRINTK`, `CONFIG_DEBUG_FS`.

**Root file system.** Compression first (SquashFS with XZ or Zstandard). Then remove: locales, headers, unused modules, symbols. Then choose: one TLS library, one shell, one language. `make graph-size` of Buildroot shows where the space goes.

**Memory.** `free` counts the page cache as used memory; look at `MemAvailable` in `/proc/meminfo`. `smem` or `smaps_rollup` divide the shared pages honestly.

## Boot time {#sec-boot-time}

![Where the time goes, and what to do](figures/ch25-boottime.pdf){#fig-boot-time width=100%}

Measure on the serial port: `grabserial -t` adds the time to each line, and includes the boot loader. A GPIO toggled by the application and an oscilloscope give the truth. Then, from the most profitable to the least:

1. The application: start it first, before the services that nobody is waiting for.
2. Remove delays: `bootdelay=0`; `rootwait` instead of `rootdelay=5`; DHCP in the background.
3. Console: `quiet`. At 115,200 bit/s, 1,000 lines of 60 characters take more than five seconds.
4. Kernel: `initcall_debug` shows the slow drivers; compile them as modules loaded later, or remove them. LZ4 decompresses faster than XZ; which one wins depends on the speed of the flash.
5. U-Boot: **[falcon mode]{.idx}**, in which the SPL starts Linux directly.
6. File system: UBIFS or SquashFS, never JFFS2 on a large partition.

The board of lab 09 announces `system ready after 2.6 s` to `4.6 s` in emulation, depending on the load of the PC. A real board of modest power, once these steps are applied, can start an application in one to three seconds.

`systemd-analyze blame` and `critical-chain` do the analysis on a system with systemd.

## Power {#sec-power}

Mechanism | Effect
---|---
[cpufreq]{.idx} | Lowers frequency and voltage; governor `schedutil`
cpuidle | Sleep states of the cores, when nothing runs
Runtime PM | Switches off each unused peripheral
Suspend to RAM | `echo mem > /sys/power/state`: only the RAM stays powered; wake up by RTC, GPIO, network
Hibernation | State on the flash; rare in embedded systems

: Power management mechanisms {#tbl-power}

The software must *let the processor sleep*. One program that wakes up 100 times per second is enough to prevent deep sleep. `powertop` finds it. Prefer events (`poll()`, interrupts) to periodic reads, and group the timers.

Measure the current with an instrument on the power supply. No software estimate replaces it.

::: exercises
1. Reduce the kernel of lab 08 for a system limited to its initramfs. The best result of your class wins.
2. Add `initcall_debug` to lab 09 and list the five slowest functions.
:::
