# C Libraries {#ch-libc}

The C library is the only software that nearly every program uses. It provides the standard functions, wraps the system calls,
starts the program, and loads shared libraries. The choice is made once: changing it means recompiling everything.

## The candidates {#sec-libc-choice}

Library | License | Compared with glibc | Typical use
---|---|---|---
[glibc]{.idx} | LGPL 2.1+ | Reference; most complete, best compatibility | Debian, Yocto by default, products with enough storage
[musl]{.idx} | MIT | Small, strict, simple static linking | Alpine, OpenWrt, containers
[uClibc-ng]{.idx} | LGPL 2.1 | Small, each function can be configured, supports processors without MMU | Buildroot by default for many years, small systems
dietlibc | GPL 2 | Very small, static programs | A few rescue tools
[newlib]{.idx}, [Picolibc]{.idx} | BSD and others | *Not for Linux programs* | Microcontrollers, firmware beside Linux

: C libraries for Linux {#tbl-libc}

::: history
The course recommended uClibc. Its last release dates from 2012. Its successor, uClibc-ng, started in 2014, publishes regular versions
and is what Buildroot calls `uclibc`. musl appeared in 2011, after the course. The threading question of 2010, NPTL or
LinuxThreads, is settled: NPTL everywhere there is an MMU.

The version of October 2010 added [EGLIBC]{.idx}, a variant of glibc with the same API and ABI, whose components could be
chosen at compilation. Debian and Yocto used it. Its improvements returned to glibc, and the project ended in 2014.
:::

**And C++?** The C library is not enough: a C++ program also needs `libstdc++`, supplied by gcc, or `libc++`, from LLVM. In 2010, uClibc
had its own small library, [uClibc++]{.idx}, incomplete; it is no longer necessary, since `libstdc++` works with uClibc-ng and musl. In Buildroot,
enable `BR2_TOOLCHAIN_BUILDROOT_CXX`. Count about two megabytes more on the target (2.5 MB for the library of Debian 13 on x86-64), or link it statically (`-static-libstdc++`) if only one program uses it.

## Measured sizes {#sec-libc-sizes}

[Lab 07](#lab-07) compiles the same small program with each toolchain, options `-Os -s`:

Toolchain | Dynamic program | Static program | Shared library and loader
---|---:|---:|---:
glibc 2.41, arm64 | 67,704 | 663,568 | 1,918,112
uClibc-ng 1.0.60, arm64 | 5,792 | 71,432 | 964,192
uClibc-ng 1.0.60, i686 | 13,512 | 62,624 | 762,188
musl 1.2.5, x86-64 | 14,024 | 46,464 | 748,000

: Sizes in bytes, from `labs/07-toolchain/compare.sh` {#tbl-libc-sizes}

How to read the table:

- The large *dynamic* glibc program on arm64 is mostly empty space: Debian's linker aligns the segments on 64 KB, so that the same
  binary works with all page sizes of this architecture. Compressed file systems remove the difference.
- *Static* programs show the real cost of the library: glibc brings locales, character conversion, and dynamic loading even to a
  program that does not use them.
- The saving on the *shared* library is about 1 MB. On a 16 MB flash this is decisive; on a 4 GB eMMC it is not a reason
  to lose compatibility.

::: history
The slides announced 1.5 to 2 MB for glibc, 400 KB for uClibc on Arm, and 70 KB for dietlibc. The first number has hardly
changed. uClibc-ng is now larger because it contains NPTL threads, wide characters, and 64-bit time by default; its
configuration can remove what you do not use.
:::

## How to choose {#sec-libc-how}

- **Default: glibc**, if the storage is above about 32 MB. Commercial binaries, Java, some databases, and many tests exist only for it.
- **musl** for small systems and static programs. Its strict respect of the standards reveals programs that depend on GNU
  extensions. Two behaviors surprise: the default stack of threads is small (128 KB), and name resolution follows other rules
  than those of glibc.
- **uClibc-ng** when the size must be adjusted function by function, or on a processor without MMU.

Whatever the choice, check these points before starting:

1. Does every library you need support it? C++, multimedia, and vendor graphics libraries are the usual problems: a binary-only
   driver for the GPU imposes its C library.
2. **Time after 2038.** On 32-bit targets `time_t` was 32 bits for a long time. musl (since 1.2) uses 64 bits; glibc needs
   `-D_TIME_BITS=64 -D_FILE_OFFSET_BITS=64` for *all* programs of the system. Devices sold today can still be in service in January 2038.
3. Locale support, if texts in several languages are displayed.

## Detecting the library in the code {#sec-libc-detect}

Well-written programs do not need this: test the feature, not the library. When it is necessary, for a diagnosis for example:

```{.c include="07-toolchain/hello.c"}
```

uClibc-ng defines `__GLIBC__` too, to satisfy programs written for glibc: test `__UCLIBC__` first. musl deliberately defines
nothing.

::: exercises
1. Configure uClibc-ng in Buildroot (`make uclibc-menuconfig`) without wide characters. What is the new size? Which packages disappear?
2. Write a program that creates a thread with a 200 KB local array. Compile it with glibc and musl. Explain, then correct it.
:::
