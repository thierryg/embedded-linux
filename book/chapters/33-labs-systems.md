# Labs 00 and 16 to 20: Complete Systems {#ch-labs-systems}

## Lab 00: The 2010 System with Current Versions {#lab-00}

**Goal.** Take the system of the original course and bring it to the current versions of all its components.

The directory `examples/` keeps four configurations of the course and its QEMU command. **They are not modified.** The course also came with the archives of its sources, in the versions of the table; they are too old to be useful, and remain available on the sites of the projects.

Component | 2010 | This lab
---|---|---
Buildroot | 2009.11 (configuration), 2010.02 (archive) | 2026.11
Linux | 2.6.30.2 (configuration), 2.6.32.9 (archive) | 7.3.11
C library | uClibc 0.9.30.1 | uClibc-ng 1.0.60
BusyBox | 1.15.2 (configuration), 1.16.0 (archive) | 1.38.0
gcc, binutils | 4.3.4, 2.19.1 | 15.3.0, 2.46.1
Processor | i386 | i686: the kernel no longer supports the 80386
Root file system | ext2, `/dev/sda` | The same, read by the ext4 driver
Network card | rtl8139 | The same

: Sixteen years of versions {#tbl-lab00}

### Step 1: can the old sources still be compiled?

Try it if you are curious: Linux 2.6.32 with a current gcc stops very early (`include/linux/compiler-gcc.h` includes a file named after the major version of the compiler, `compiler-gcc4.h`, and none exists for later versions). uClibc 0.9.30 and Buildroot 2010 meet problems of the same kind: a source tree
ages with its tools. This is the reason to archive the build environment with the sources.

### Step 2: migrate the kernel configuration

```{.sh include="00-from-2010/migrate-kernel.sh"}
```

```
enabled in 2010:        293
enabled after migration: 835
lost on the way:        74 (see /work/build/linux-i686/lost.txt)
result: /work/out/linux-i686.defconfig (101 lines)
```

Read `lost.txt`, and classify the names: options that became permanent (`CONFIG_ANON_INODES`, `CONFIG_HOTPLUG`), renamed or replaced (`CONFIG_IOSCHED_CFQ`, `CONFIG_PREEMPT_VOLUNTARY`), and removed (`CONFIG_M386`, `CONFIG_SYSCTL_SYSCALL`). The fragment adds what must be corrected:

```{.sh include="00-from-2010/modern-i686.config"}
```

### Step 3: write a new Buildroot configuration

The old `.config` cannot be converted: nearly all its symbols changed names. Write its *decisions* again: architecture, C library, kernel, file system, and packages. The result has about twenty lines, in `emblab_i686_defconfig`.

### Step 4: build and start

```
$ make            # build
$ make run        # start; log in as root
$ make check
emblab login: root
Embedded Linux labs - system built by Buildroot
# labinfo
compiler: gcc 15.3.0
pointers: 32 bits, little endian
C library: uClibc-ng 1.0.60
kernel: Linux 7.3.11-lab on i686
# free -m
              total        used        free      shared  buff/cache   available
Mem:            119           4         112           0           2         111
```

The kernel image is 3.7 MB, the root file system 900 KB in SquashFS, and 4 MB of memory are used after the start. The system of 2010 is still small.

The QEMU command also changed: `qemu` became `qemu-system-i386`, a serial console replaces the graphic mode `vga=784`, and `-drive` replaces `-hda`.

**Question.** Migrate `examples/config_busybox` in the same way: copy it to the build directory of BusyBox as `.config`, then run `make oldconfig`. It contains an absolute path to a toolchain. Which one, and why must a configuration never contain that?

## Lab 16: A Debian Root File System {#lab-16}

**Goal.** Obtain a complete Debian system for arm64, without a board and without registering an emulator on the host.

**You need** lab 08. debootstrap needs root: use the container.

```
$ docker run --rm -it -v "$PWD:/book" -v embedded-lab:/work embedded-lab
# cd 16-debootstrap && ./test.sh
```

1. The first stage downloads and extracts the packages.
2. The board starts with `init=/first-boot`, and finishes the installation itself. In emulation this takes several minutes.
3. The next start is that of an ordinary Debian system, with systemd.

```{.sh include="16-debootstrap/build.sh"}
```

```
$ make check
Debian GNU/Linux 13 (trixie) on aarch64
98
/dev/root       974M  305M  602M  34% /
lab 16: OK
```

98 is the number of installed packages. Compare the 305 MB used with the 2 MB of the systems of labs 09 and 11: this is the price of a general-purpose distribution.

**Questions.** (1) Why is `init=/first-boot` better than a service for this step? (2) The first version of this lab did not install `udev`; the login prompt never appeared. Why? (3) Which steps are still necessary to make a product of it?

**Answers.** (1) systemd itself is not configured yet. (2) systemd starts `serial-getty@ttyAMA0` when the device unit `dev-ttyAMA0.device` appears, and udev is the program that announces it. (3) See [section](#sec-debian-product): identity of each device, passwords, updates, read-only system.

## Lab 17: Latency with PREEMPT_RT {#lab-17}

**Goal.** Write a periodic real-time thread, measure its latency, and understand the limits of the measurement.

**You need** labs 08 (with `build.sh rt`) and 09. **File.** `labs/17-realtime/latency.c`, listing in [chapter 29](#sec-rt-program).

1. Write a loop of 1 ms with `clock_nanosleep()` on absolute dates, and measure the delay.
2. Add a load: infinite loops, writing. Compare.
3. Add `SCHED_FIFO`, `mlockall()`, and compare again.
4. Execute the same program on the PREEMPT_RT kernel: `make check` does both.

One run, in emulation, gave:

Kernel | System | Average | Maximum
---|---|---:|---:
`PREEMPT` | idle | 148 µs | 2,886 µs
`PREEMPT` | loaded | 476 µs | 5,052 µs
`PREEMPT_RT` | idle | 406 µs | 15,250 µs
`PREEMPT_RT` | loaded | 1,152 µs | 15,246 µs

: Latencies in QEMU: *not* a comparison of the kernels {#tbl-latency}

PREEMPT_RT seems worse! **These numbers are worthless**, and showing them is the purpose of the table. QEMU translates the instructions of the processor in an ordinary process, which the host interrupts at any time; other builds were running on the PC during the measurement. The lab proves that the program and the kernel
work. Only the real board, under the real load, tells the latency.

**Question.** What else must be measured before promising a deadline to a customer?

**Answer.** The complete reaction, from the electrical event to the output (with an oscilloscope), for hours or days, with the network, storage, and display active, at the extreme temperatures of the product.

## Lab 18: The Complete Chain {#lab-18}

**Goal.** Switch the board on and follow every link, from the first instruction of U-Boot to an application that answers on the network. QEMU receives only a boot loader and a disk: no kernel, no command line, as on a real board.

![The complete chain and the files involved](figures/ch33-chain.pdf){#fig-chain width=100%}

Aspect | [Lab 10](#lab-10) | This lab
---|---|---
Boot method | Fixed command, signed FIT image | Standard boot, `extlinux.conf` menu
Root file system | Initramfs in memory | ext4 partition, and SquashFS for rescue
System | BusyBox, static, glibc | Buildroot, uClibc-ng, BusyBox, `labd`

: Two ways to start from U-Boot {#tbl-lab18}

**Files.** `labs/18-full-chain/`: `uboot.config`, `extlinux.conf`, `genimage.cfg`, `build.sh`, `run.sh`, `chain.exp`, `test.sh`. The kernel and the root file systems are those of [lab 11](#lab-11); the script builds them if they are missing.

### Step 1: U-Boot

Start from `qemu_arm64_defconfig` and add a fragment. The boot command names no file: `bootflow scan` looks for a system on the disk.

```{.sh include="18-full-chain/uboot.config"}
```

### Step 2: the boot menu

```{.sh include="18-full-chain/extlinux.conf"}
```

The root file system is designated by the *name* of its partition, `PARTLABEL=`, and not by `/dev/vda2`: the line stays correct if another disk is added.

### Step 3: the disk

```{.sh include="18-full-chain/genimage.cfg"}
```

```{.sh include="18-full-chain/build.sh"}
```

### Step 4: start

```
$ make            # build
$ make run        # Ctrl+A X to quit
U-Boot 2026.10-chain (Dec 24 2026 - 12:10:19 +0000)
DRAM:  256 MiB
Hit any key to stop autoboot: 0
Scanning bootdev 'virtio-blk#31.bootdev':
  0  extlinux     ready   virtio       1  … /extlinux/extlinux.conf
Embedded Linux labs
1:      Buildroot system (ext4, read-write)
2:      Rescue system (SquashFS, read-only)
Enter choice: 1:        Buildroot system (ext4, read-write)
Retrieving file: /Image
Starting kernel ...
```

Then do it by hand. Press a key during the countdown, and type the steps that `bootflow` executed for you:

```
=> virtio scan
=> part list virtio 0
=> ls virtio 0:1
=> load virtio 0:1 ${kernel_addr_r} Image
=> setenv bootargs console=ttyAMA0 root=PARTLABEL=rootfs rootwait rw
=> booti ${kernel_addr_r} - ${fdtcontroladdr}
```

### Step 5: check each link

`make check` starts the board, logs in, writes a file, and restarts. It then chooses the rescue system, and reads the file again from there:

```
ok  : boot loader     U-Boot 2026.10-chain (Dec 24 2026 - 12:10:19 +0000)
ok  : boot menu       Embedded Linux labs
ok  : kernel          kernel: Linux 7.3.11-lab on aarch64
ok  : C library       C library: uClibc-ng 1.0.60
ok  : command line    console=ttyAMA0 root=PARTLABEL=rootfs rootwait rw
ok  : root (ext4)     /dev/root on / type ext4 (rw,relatime)
ok  : application     beats   0
ok  : rescue          /dev/root on / type squashfs (ro,relatime,errors=continue)
ok  : data kept       saved
```

**Questions.** (1) Where does the kernel's device tree come from, since the disk contains none? (2) In `extlinux.conf`, change `PARTLABEL=rootfs` to `PARTLABEL=nothing`. What happens, and why does the board never restart by itself? (3) What does this chain lack for a product?

**Answers.** (1) QEMU puts it at the start of the RAM; U-Boot uses it for itself, then gives it to Linux. On a real board, add an `fdt` line to the menu. (2) `rootwait` waits without a limit for a partition that does not exist. Use `rootwait=10` and `panic=5`, and a watchdog. (3) The signature of lab 10, two updatable systems with a counter of attempts ([section](#sec-updates)), and a U-Boot prompt that is closed.

**On a real board** the chain has one more link at the start: the Boot ROM loads the SPL, which initializes the DRAM. QEMU gives a memory that already works, and executes `u-boot.bin` directly.

## Lab 19: The U-Boot Environment, from the Factory to Linux {#lab-19}

**Goal.** Store the environment of U-Boot in flash, in two copies; read and change it from Linux; choose the next start; and return automatically to a working system after a failed update.

**Read first:** [the U-Boot environment](#ch-uboot-env).

The board of lab 18 receives its two flash banks. U-Boot is in the first. The second contains the environment:

Partition | Position in flash | Size | Content
---|---|---|---
`mtd0` `u-boot` | 0x0000000 | 64 MB | U-Boot, read-only for Linux
`mtd1` `env` | 0x4000000 | 256 KB | Environment
`mtd2` `env-redund` | 0x4040000 | 256 KB | Second copy
`mtd3` `spare` | 0x4080000 | 63.5 MB | Free

: Partitions of the flash {#tbl-lab19}

### Step 1: U-Boot and its environment

```{.sh include="19-uboot-env/uboot.config"}
```

The factory values are in [`factory-env.txt`](#sec-env-factory). `build.sh` adds them to the default values of U-Boot, and `mkenvimage` makes the binary.

```{.sh include="19-uboot-env/build.sh"}
```

### Step 2: Linux

The Buildroot configuration of lab 11 contains `libubootenv`, the file `/etc/fw_env.config`, and a small script:

```{.sh include="11-buildroot/external/board/emblab/overlay/etc/init.d/S15flash"}
```

### Step 3: try it

```
$ make run
# cat /proc/mtd
# fw_printenv system bootlimit
system=linux
bootlimit=2
# fw_setenv once rescue; reboot
```

The board starts the rescue system. Restart it again: the normal system is back. Then simulate an update that does not start:

```
# printf 'system=broken\nupgrade_available=1\nbootcount=0\n' > /tmp/e
# fw_setenv -s /tmp/e; reboot
…
Kernel panic - not syncing: VFS: Unable to mount root fs on unknown-block(0,0)
…
Kernel panic - not syncing: VFS: Unable to mount root fs on unknown-block(0,0)
…
Warning: Bootlimit (2) exceeded. Using altbootcmd.
too many failed starts, back to the rescue system
```

### Step 4: automatic test

```
$ make check
ok  : environment read from flash
ok  : partitions seen by Linux
ok  : read by root and by a plain user
ok  : write refused to a plain user
ok  : write refused on a ro partition
ok  : one start of the rescue system
ok  : kernel parameter added
ok  : 'once' forgotten by U-Boot
ok  : then the normal system again
ok  : two failed starts
ok  : automatic return
lab 19: OK
```

### A fault found on the way

At first, `fw_setenv` failed, with `buffer write error (status timeout)` in the kernel log. Reading worked, and `dd` of a complete block too. The difference: after writing the data, `fw_setenv` writes *one byte*, the flag. The Linux driver writes it through the buffer of the chip, as a buffer of one word, and the QEMU 10.0 model never starts such a write. The correction is a patch of one line in the external tree, `FORCE_WORD_WRITE`. The method is worth remembering: find the smallest operation that fails, then read the source of *both* sides.

**Questions.** (1) Why two copies, while one has a checksum? (2) Why does the counter increase only if `upgrade_available` is 1? (3) `fw_setenv` was interrupted by a power cut. What does U-Boot find? (4) What happens if an attacker can execute `fw_setenv`?

**Answers.** (1) The checksum *detects* the damage; only the other copy repairs it. (2) Otherwise the flash is written at each start, and a user who turns the device off three times in succession would start the rescue system. (3) The copy being written is invalid, or not yet marked as active: U-Boot uses the other one, with the old values. (4) They choose the kernel parameters, thus `init=/bin/sh`: see [the security section](#sec-env-security).

## Lab 20: MBR, GPT, UEFI, and U-Boot on a PC {#lab-20}

**Goal.** Start an x86-64 machine in four ways, and look at the two partition tables byte by byte.

**Read first:** [MBR, GPT, and UEFI](#ch-uefi).

### Step 1: write an MBR

The source `mbr.S` is [in the chapter](#sec-mbr-boot); the boot sector of the partition only displays a message:

```{.asm include="20-x86-uefi/vbr.S"}
```

```
$ make
$ make run-mbr                 # Ctrl+A X to quit
MBR: running at 0x0600
VBR: started from the active partition
```

### Step 2: Linux as an EFI program

The kernel contains its command line and its initramfs. It has 4.4 MB, and it is the only file necessary:

```{.sh include="20-x86-uefi/x86_64.config"}
```

```
$ make run-uefi
BdsDxe: starting Boot0001 "UEFI Misc Device" from PciRoot(0x0)/Pci(0x2,0x0)
LINUX: 7.3.11-uefi on x86_64
efi: EFI v2.7 by Debian distribution of EDK II
BOOT: UEFI, 64-bit firmware
VARIABLES: 23
Boot0000 Boot0001 Boot0002 BootCurrent BootOptionSupport BootOrder
```

### Step 3: U-Boot between UEFI and Linux

```{.sh include="20-x86-uefi/uboot-payload.config"}
```

`make run-payload` displays the messages of OVMF, then those of U-Boot, then those of Linux.

### Step 4: U-Boot in place of UEFI

```{.sh include="20-x86-uefi/uboot-firmware.config"}
```

`make run-firmware` starts *the same disk* as step 2. Compare the line `efi: EFI v2.11 by Das U-Boot`, and the number of variables: 10.

### Step 5: look at the disks

```
$ cd $LAB_WORK/out/x86
$ sfdisk -d mbr.img; hexdump -C -s 446 -n 66 mbr.img
$ sgdisk -p -i 1 direct.img
$ hexdump -C -n 1152 direct.img
```

### The scripts

```{.sh include="20-x86-uefi/build.sh"}
```

```{.sh include="20-x86-uefi/run.sh"}
```

**Questions.** (1) Why does the MBR move itself? (2) In step 3, who reads the FAT partition, and how many times? (3) The disk of step 2 also starts on a machine whose variables are empty. Why? (4) What would be missing to sell this as a product?

**Answers.** (1) The next stage expects to be loaded at the same address, 0x7c00. (2) OVMF, to load U-Boot; then U-Boot, with its own driver, to load Linux. (3) Because of the default name `/EFI/BOOT/BOOTX64.EFI`. (4) A signature with Secure Boot and your own keys, a second system, and a way to choose it, for example `BootNext`.

**On a real PC**, write `direct.img` to a USB stick and disable Secure Boot. Do *not* try `u-boot.rom` there: it contains nothing to initialize a real memory. We tested only in QEMU.
