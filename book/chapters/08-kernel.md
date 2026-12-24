# The Linux Kernel: Configure, Build, Install {#ch-kernel}

The kernel is the heart of the system: it shares the processor between processes, manages memory, talks to the devices, and gives programs a uniform
interface. It is *monolithic*, one program in one address space, but *modular*: parts can be loaded while it runs.

## Versions and sources {#sec-kernel-versions}

The official site is <https://www.kernel.org>. A new version (7.2, 7.3, 7.4…) appears every nine to ten weeks. Several branches live in parallel:

Branch | Example (December 2026) | For
---|---|---
Mainline | 7.4 | Development of the next features
Stable | 7.3.11 | Corrections of the last version, for about three months
[Longterm]{.idx key="kernel!longterm (LTS)"} (LTS) | 6.18.71, 6.12.123 | Corrections for several years: **products**
Vendor | "5.15 from the chip maker" | Support for a chip that is not upstream yet

: Kernel branches {#tbl-kernel-branches}

The first digits have no particular meaning: 7.0 followed 6.19 because the numbers were becoming large.

The best situation is a board supported by the main kernel. A vendor branch with thousands of private changes cannot be updated: when choosing a chip, look for it
in `arch/arm64/boot/dts/` of the main kernel, *before* looking at the price.

```
$ curl -O https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.11.tar.xz
$ sha256sum linux-7.3.11.tar.xz       # compare with sha256sums.asc of the same directory
```

Directory | Content
---|---
`arch/` | Code specific to each architecture, configurations, device trees
`drivers/` | Drivers: the largest part
`fs/`, `net/`, `mm/`, `kernel/` | File systems, network, memory, scheduler and core
`include/uapi/` | The interface with programs
`Documentation/` | The documentation, including `admin-guide/kernel-parameters.txt`
`tools/` | Programs that work with the kernel: perf, selftests

: The kernel source tree {#tbl-kernel-tree}

## Configuration {#sec-kernel-config}

The kernel has more than 20,000 option entries, described in files named `Kconfig` and stored in one text file, `.config`. An option is built in (`=y`), built as a
module (`=m`), absent (`# CONFIG_X is not set`), or has a value.

```
CONFIG_EXT4_FS=y
CONFIG_I2C_STUB=m
# CONFIG_VT is not set
CONFIG_NR_CPUS=8
```

Command | Use
---|---
`make menuconfig` / `nconfig` | Interactive configuration in the terminal; `/` searches an option
`make xconfig` / `gconfig` | The same in a window
`make defconfig` | Default configuration of the architecture
`make name_defconfig` | A configuration from `arch/…/configs/`
`make allnoconfig` / `tinyconfig` | The minimum: a starting point to add what is needed
`make localmodconfig` | Only the modules used by the *running* machine
`make olddefconfig` | Adapt an old `.config`: defaults for the new questions
`make oldconfig` | The same, but ask each question
`make savedefconfig` | Write only what differs from the defaults: the file to keep in version control
`scripts/config -e EXT4_FS` | Change one option from a script
`scripts/diffconfig a b` | Compare two configurations

: Kernel configuration commands {#tbl-kconfig}

If the option `CONFIG_IKCONFIG_PROC` is set, a running kernel gives its own configuration: `zcat /proc/config.gz`.

### Kconfig silently refuses {#sec-kconfig-depends}

An option has dependencies. When they are not satisfied, Kconfig *removes the line without an error*. The first version of the configuration of [lab 08](#lab-08)
asked for `CONFIG_NFS_FS=y`, and got nothing:

```
config NFS_FS
        tristate "NFS client support"
        depends on INET && FILE_LOCKING && MULTIUSER
```

`allnoconfig` had also removed `FILE_LOCKING`. In `menuconfig`, search with `/` and read the line `Depends on`. In a script, compare the result with the request, as
`labs/08-kernel/build.sh` does.

### Fragments {#sec-fragments}

A complete `.config` has thousands of lines that nobody reads. A better method is a base plus small thematic files, the [configuration fragments]{.idx}:

```
$ make defconfig
$ scripts/kconfig/merge_config.sh .config board.config debug.config
```

The fragment of the labs documents why each block is there:

```{.sh include="08-kernel/virt.config"}
```

### Bringing an old configuration forward {#sec-migrate}

The `examples/` directory contains the configuration used in the 2010 course, for Linux 2.6.30.2. [Lab 00](#lab-00) gives it to `olddefconfig` of Linux 7.3.11:

```
enabled in 2010:        293
enabled after migration: 835
lost on the way:        74 (see /work/build/linux-i686/lost.txt)
```

The operation succeeds, and that is the danger. Among the 74 names that no longer exist is `CONFIG_M386`, the processor. Kconfig replaced it with its default
choice, `MATOM`, for an Intel Atom. `CONFIG_DEVTMPFS`, which current systems expect, remained disabled because it was unknown in 2010. **After a jump of several
versions, read what was lost and what was added.** For a very old file, starting again from a defconfig is often faster.

## Building {#sec-kernel-build}

```
$ export ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-
$ make O=../build defconfig
$ make O=../build -j$(nproc) Image modules dtbs
```

- `ARCH` is the name of the directory in `arch/`; `CROSS_COMPILE` is the prefix of the tools, with its final dash. Forget them once and the configuration becomes that
  of a PC.
- `O=` puts all products in a separate directory: one source tree serves several configurations.

Result | Meaning
---|---
`vmlinux` | ELF file with symbols: for the debugger, not for booting
`arch/arm64/boot/Image`, `Image.gz` | arm64, RISC-V
`arch/arm/boot/zImage` | 32-bit Arm, decompresses itself
`arch/x86/boot/bzImage` | x86
`arch/*/boot/dts/**/*.dtb` | Device trees
`*.ko` | Modules
`System.map` | Addresses of the symbols

: Products of a kernel build {#tbl-kernel-products}

`make clean` removes the objects, `make mrproper` also the configuration, and `make distclean` also editor backups and similar files.

::: history
The course said that `bzImage` is "compressed (zlib)". The *b* means *big*, not bzip2, and the compression is a choice: gzip, LZ4 (fast), XZ
(small), or Zstandard (a good compromise).
:::

## Installing {#sec-kernel-install}

On a PC, `make install` copies the kernel to `/boot`. For a target, copy the image to the place where the boot loader looks for it, and give the modules an
alternate root:

```
$ make O=../build INSTALL_MOD_PATH=/path/to/rootfs INSTALL_MOD_STRIP=1 modules_install
```

::: warning
Without `INSTALL_MOD_PATH`, `sudo make modules_install` writes in `/lib/modules` *of the host*.
:::

## Kernel parameters {#sec-kernel-parameters}

The command line changes the behavior without a new build. The parameters of a module that is built in are written `module.parameter=value`.

Parameter | Effect
---|---
`console=ttyS0,115200` | Where to print; the last one also becomes `/dev/console`
`earlycon` | Print before the real driver is ready: the first tool when the kernel is silent
`root=/dev/mmcblk0p2`, `root=PARTUUID=…` | Root file system; `PARTUUID` does not depend on the order of the devices
`rootwait` | Wait for the device: necessary for USB and memory cards
`rootfstype=`, `rootflags=`, `ro`, `rw` | How to mount the root
`init=`, `rdinit=` | First program
`ip=dhcp`, `nfsroot=` | Network and NFS root ([chapter 18](#ch-network-boot))
`mtdparts=` | Partitions of the flash
`quiet`, `loglevel=7` | Fewer or more messages; `quiet` also makes the boot faster
`panic=5` | Reboot five seconds after a panic: indispensable in the field
`isolcpus=`, `nohz_full=`, `irqaffinity=` | Real time ([chapter 29](#ch-realtime))
`initcall_debug` | Duration of each initialization function

: Useful kernel parameters {#tbl-kernel-parameters}

`cat /proc/cmdline` shows the line that was really received. The complete list is in `Documentation/admin-guide/kernel-parameters.txt`.

::: exercises
1. Do [lab 08](#lab-08), then remove `CONFIG_SERIAL_AMBA_PL011_CONSOLE` and boot. Find the problem without putting the option back, with `earlycon`.
2. Which options of `virt.config` can be removed if the system stays in its initramfs? How many bytes does it save?
3. Build the kernel with each compression method. Compare size and boot time.
:::
