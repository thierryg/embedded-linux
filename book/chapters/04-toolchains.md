# Cross-Compilation and Toolchains {#ch-toolchains}

A [cross compiler]{.idx} runs on one machine and produces code for another. This chapter explains what is in a toolchain,
where to get one, and how to compile other people's software with it.

## What is in a toolchain {#sec-toolchain-parts}

![The parts of a cross toolchain and their role](figures/ch04-toolchain.pdf){#fig-toolchain width=95%}

Component | Role
---|---
[binutils]{.idx} | `as` (assembler), `ld` (linker), `ar`, `objcopy`, `objdump`, `readelf`, `strip`, `nm`
Kernel headers | The system calls and structures of the kernel, for the C library and programs
C library | glibc, uClibc-ng, or musl ([chapter 5](#ch-libc)), with the dynamic loader
gcc or clang | The compiler; gcc brings its own support library, `libgcc`
gdb | The debugger, usually with `gdbserver` for the target

: Components of a toolchain {#tbl-toolchain}

There is a circular dependency: the C library must be compiled, by a compiler that needs the C library. Build tools solve it in
three steps: a minimal gcc without a C library, then the C library, then the complete gcc.

### The name of the target {#sec-tuple}

Tools are named by a [target tuple]{.idx} `architecture-vendor-system-abi`:

- `aarch64-linux-gnu`: 64-bit Arm, Linux, glibc (the vendor is omitted);
- `arm-linux-gnueabihf`: 32-bit Arm, glibc, EABI calling convention, hardware floating point;
- `i686-buildroot-linux-uclibc`: x86, made by Buildroot, uClibc-ng;
- `arm-none-eabi`: *no* operating system. This one is for microcontrollers and cannot build Linux programs.

The [ABI]{.idx} (*application binary interface*) defines how arguments are passed and structures laid out. All the
binaries of a system must follow the same one: a program and a library with different floating point conventions cannot
be linked.

### Compatibility of kernel headers {#sec-kernel-headers}

The kernel guarantees that old programs keep working on newer kernels. The contrary is not true. The rule is
therefore: **the headers used by the toolchain must not be newer than the kernel of the target**. With recent headers, a
library may use system calls that the old kernel does not have.

## Getting a toolchain {#sec-get-toolchain}

Source | Advantages | Limits
---|---|---
Distribution (`gcc-aarch64-linux-gnu`) | One command | glibc only, recent, not chosen by you
Arm, Bootlin, chip makers | Ready to use, documented versions | Few options
Buildroot | Exactly the options you want | Compiled once: 15 to 40 minutes
crosstool-NG | Every option, only a toolchain | Compiled as well
Yocto | Built as part of the system, exported as an SDK | Large

: Where to find a cross toolchain {#tbl-get-toolchain}

::: history
In 2010, Denx distributed the [ELDK]{.idx} (*Embedded Linux Development Kit*): compiler, debugger, and libraries already compiled for PowerPC, Arm, and
MIPS, installed with RPM. Its last versions were based on Yocto; the project has stopped. [Scratchbox]{.idx} hid cross-compilation behind QEMU, for the Nokia
tablets. The prebuilt toolchains of Arm and Bootlin, and the SDKs exported by Buildroot and Yocto, replace them.
The slides also mentioned patches to compile the kernel with the Intel compiler. The alternative to gcc is now [Clang]{.idx}, supported officially: `make LLVM=1`.
:::

[crosstool-NG]{.idx} has the same interface as the kernel configuration:

```
$ ct-ng list-samples
$ ct-ng aarch64-unknown-linux-musl       # start from a sample
$ ct-ng menuconfig                       # adjust
$ ct-ng build
```

::: tip
Keep the toolchain of a product with its sources, with the exact version. A new compiler can produce larger code, reject old
programs, or reveal hidden bugs; change it on purpose, not because the PC was updated.
:::

## Using it {#sec-use-toolchain}

```
$ aarch64-linux-gnu-gcc -O2 -Wall -o hello hello.c
$ file hello
hello: ELF 64-bit LSB pie executable, ARM aarch64, version 1 (SYSV), dynamically
linked, interpreter /lib/ld-linux-aarch64.so.1, …
```

### The sysroot {#sec-sysroot}

The [sysroot]{.idx} is the directory that the compiler treats as the root of the target: it looks there for `usr/include`
and `usr/lib`. `gcc -print-sysroot` shows it. Add a library to the project by installing it *in the sysroot*, never by adding
`-I/usr/include`, which would bring the headers of the PC. Build systems call this directory *staging*.

### Which libraries does a program need? {#sec-needed}

```
$ aarch64-linux-gnu-readelf -d hello | grep NEEDED
 0x0000000000000001 (NEEDED)             Shared library: [libc.so.6]
$ aarch64-linux-gnu-readelf -l hello | grep interpreter
      [Requesting program interpreter: /lib/ld-linux-aarch64.so.1]
```

::: history
The course suggested `ldd` to list the libraries. `ldd` works by *running* the dynamic loader of the program, so it fails on a
foreign binary (*not a dynamic executable*). `readelf -d` reads the file and works for every architecture. It gives the direct
dependencies only: repeat it on each library.
:::

When the shell of the target answers `not found` for a file that is there, the missing file is the *interpreter*: the program was
linked with another C library than that of the target.

### Static or dynamic linking {#sec-static}

A static program contains the library code it uses and depends on nothing: ideal for an initramfs, a rescue tool, or a first
test. With several programs, sharing one library is smaller, and a security correction in the library needs only one
update. With glibc, static programs still cannot use some functions, such as those that look up users and hosts,
without the shared library. The LGPL also has a consequence on static linking: see [chapter 34](#ch-licenses).

### Optimization options

`-march=` or `-mcpu=` selects the instructions: a program compiled for a newer core stops with `Illegal instruction` on an older one.
`-Os` optimizes for size. `-ffunction-sections -fdata-sections` with `-Wl,--gc-sections` removes unused functions. `strip`
removes the symbols from the copy that goes to the target; keep the original for the debugger. `-flto` optimizes across
files.

## Cross-compiling an existing project {#sec-cross-projects}

### Makefiles

A good Makefile uses the variables `CC`, `CFLAGS`, and `LDFLAGS`, and lets the caller change them:

```
$ make CC=aarch64-linux-gnu-gcc
$ make CROSS_COMPILE=aarch64-linux-gnu- ARCH=arm64      # kernel, BusyBox, U-Boot style
```

### Autotools {#sec-autotools}

Many projects contain a `configure` script generated by the [autotools]{.idx}. The developer writes `configure.ac` and
`Makefile.am`; the user runs `configure`, which examines the system and writes the Makefiles.

![From the files of the developer to the Makefile](figures/ch04-autotools.pdf){#fig-autotools width=100%}

```
$ ./configure --build=x86_64-linux-gnu --host=aarch64-linux-gnu --prefix=/usr
$ make
$ make DESTDIR=$PWD/staging install
```

- `--build` is the machine that compiles, `--host` the machine that will *run* the result. `--target` only matters for compilers.
- `--prefix` is the place on the target; `DESTDIR` is where to put the files for the moment. Never confuse them: the prefix is
  often written into the program.
- `configure` normally compiles and *runs* small tests. It cannot run them for another machine. A well-written script then uses a
  safe assumption; otherwise give it the answer: `ac_cv_func_malloc_0_nonnull=yes ./configure …`.

### CMake and Meson

```{.cmake}
# toolchain-arm64.cmake: cmake -DCMAKE_TOOLCHAIN_FILE=toolchain-arm64.cmake -B build
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)
set(CMAKE_C_COMPILER aarch64-linux-gnu-gcc)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)   # never the libraries of the host
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)  # but the programs of the host
```

Meson uses a *cross file* with the same information (`meson setup build --cross-file arm64.ini`).

### pkg-config

[`pkg-config`]{.idx key="pkg-config"} prints the options needed to use a library. For cross-compilation, point it to the sysroot:

```
$ export PKG_CONFIG_SYSROOT_DIR=/path/to/sysroot
$ export PKG_CONFIG_LIBDIR=$PKG_CONFIG_SYSROOT_DIR/usr/lib/pkgconfig
```

`PKG_CONFIG_LIBDIR` *replaces* the default directories; `PKG_CONFIG_PATH` only adds to them, and the libraries of the PC would still
be found.

After three or four libraries, this manual work becomes slow and fragile. That is the moment to use a
[build system](#ch-buildroot), which does it for thousands of packages.

::: exercises
1. Do [lab 07](#lab-07). Why is the smallest dynamic program not the best choice when it is the only program of the system?
2. Cross-compile `zlib`, install it in a private sysroot, and link a program with it.
3. Compile a program with `-mcpu=cortex-a76` and run it with `qemu-aarch64 -cpu cortex-a53`. What happens, and when?
:::
