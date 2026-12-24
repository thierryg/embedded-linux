# The Boot Sequences of the Labs {#ch-boot-sequences}

[Chapter 6](#ch-boot) described the general principle. This one follows each system built in this book from the first instruction to the prompt. The lines are extracts from real logs; complete logs are in `labs/reference/logs/`.

::: note
QEMU replaces the first link: the memory already works, and QEMU itself copies the first program. A real board has a Boot ROM and an SPL before what is shown here. The times are those of an emulator.
:::

Lab | First program | Loads the kernel | Root file system | init
---|---|---|---|---
00 | SeaBIOS | QEMU | ext4, SATA/IDE disk | BusyBox
09, initramfs | QEMU stub | QEMU | initramfs | `/init` script
09, 11 | QEMU stub | QEMU | ext4, virtio disk | BusyBox
10 | U-Boot | U-Boot, signed FIT | initramfs | `/init` script
12 | U-Boot | U-Boot, TFTP | NFS | BusyBox
16 | QEMU stub | QEMU | ext4 | systemd
18 | U-Boot | U-Boot, `extlinux.conf` | ext4 or SquashFS | BusyBox
19 | U-Boot in flash | U-Boot, environment | ext4 or SquashFS | BusyBox
20 | SeaBIOS, OVMF, or U-Boot | Four variants | initramfs inside the kernel | `/init` script

: Who starts what {#tbl-boot-labs}

## What all kernels do {#sec-seq-kernel}

Compare the logs: between `Linux version` and `Run`, they are nearly the same.

```
[    0.000000] Booting Linux on physical CPU 0x0000000000 [0x410fd034]
[    0.000000] Linux version 7.3.11-lab … (Buildroot 2026.11) 15.3.0 …
[    0.000000] Machine model: linux,dummy-virt
[    0.000000] psci: PSCIv1.1 detected in firmware.
[    0.000000] Kernel command line: root=/dev/vda rw console=ttyAMA0
[    0.012816] VFS: Finished mounting rootfs on nullfs
[    0.101091] Memory: 239644K/262144K available (8064K kernel code, …)
[    0.112794] devtmpfs: initialized
[    0.244362] squashfs: version 4.0 (2009/01/31) Phillip Lougher
[    0.871167] EXT4-fs (vda): mounted filesystem …
[    0.871514] VFS: Mounted root (ext4 filesystem) on device 254:0.
[    0.872502] devtmpfs: mounted
[    0.873889] VFS: Pivoted into new rootfs
[    0.901404] Freeing unused kernel memory: 832K
[    0.903858] Run /sbin/init as init process
```

Line | What happened
---|---
`Booting Linux on physical CPU` | First message of `start_kernel()`. It is kept in memory: the console does not exist yet
`Machine model` | The device tree is readable. It is the first thing to check on a new board
`Kernel command line` | What was *really* received
`Memory` | The page allocator works
`devtmpfs: initialized` | The driver model starts; then the `initcall` levels, in order
`Mounted root` | The driver of the disk and the file system worked
`Freeing unused` | The `__init` code is erased: the kernel has finished
`Run /sbin/init` | First program in user space

: Reading a boot log {#tbl-boot-log}

## Lab 00: PC, i686 {#sec-seq-00}

```{.seq caption="Lab 00: start of the i686 system" #fig-seq-00}
participants: SeaBIOS, Option ROM, Linux, BusyBox init, Services
SeaBIOS: tests, PCI, memory map (e820)
SeaBIOS -> Option ROM: "Booting from ROM.."
Option ROM: gets bzImage and the command line from QEMU
Option ROM -> Linux: 16-bit entry point of bzImage
Linux: asks the BIOS for the memory map, protected mode, decompression
Linux: ACPI, PCI, SCSI, mounts /dev/sda
Linux -> BusyBox init: Run /sbin/init
BusyBox init -> Services: rcS: S01syslogd … S99
BusyBox init: getty, login
```

```
SeaBIOS (version 1.16.3-debian-1.16.3-2)
Booting from ROM..
Linux version 7.3.11-lab … (i686-buildroot-linux-uclibc-gcc.br_real …)
BIOS-provided physical RAM map:
BIOS-e820: [mem 0x0000000000100000-0x0000000007fdffff]  System RAM
Kernel command line: root=/dev/sda rw console=ttyS0
VFS: Mounted root (ext4 filesystem) on device 8:0.
Run /sbin/init as init process
```

The option `-kernel` of QEMU installs a small ROM that plays the role of the boot loader. There is no device tree: the BIOS gives the memory map, ACPI and PCI give the devices.

## Labs 09 and 11: arm64 without a boot loader {#sec-seq-09}

QEMU places the kernel, the device tree, and possibly the initramfs in RAM, then executes a few instructions that load the address of the device tree into `x0` and jump to the kernel. This is exactly the contract of a boot loader on arm64.

```{.seq caption="Labs 09 and 11: two kinds of root" #fig-seq-09}
participants: QEMU, Linux, initramfs, ext4 disk, init
QEMU -> Linux: x0 = device tree
Linux: MMU, memory, drivers
== variant 1: initramfs ==
Linux -> initramfs: unpacks the archive in rootfs
initramfs -> init: Run /init
== variant 2: root=/dev/vda ==
Linux -> ext4 disk: mounts the root
ext4 disk -> init: Run /sbin/init
init: inittab, rcS, services, login
```

initramfs | ext4 disk
---|---
`Unpacking initramfs...` | `EXT4-fs (vda): mounted filesystem`
`Freeing initrd memory: 1160K` | `VFS: Mounted root … on device 254:0`
`Run /init as init process` | `Run /sbin/init as init process`

: The lines that differ {#tbl-seq-09}

In user space, BusyBox reads `/etc/inittab` and Buildroot continues with `/etc/init.d/rcS`, which executes the `S??*` scripts in order:

```
Starting syslogd: OK
Starting klogd: OK
Starting network: udhcpc: started, v1.38.0
Starting crond: OK
Starting labd: OK
emblab login:
```

## Lab 10: U-Boot and a signed image {#sec-seq-10}

```{.seq caption="Lab 10: verified start" #fig-seq-10}
participants: U-Boot, Disk, FIT image, Linux, init
U-Boot: relocation to the top of the RAM, drivers
U-Boot: environment from nowhere: compiled values
U-Boot -> Disk: load image.itb at 0x48000000
U-Boot -> FIT image: check the signature with the key in its own device tree
FIT image --> U-Boot: sha256,rsa2048:dev+ OK
U-Boot -> FIT image: check the hash of kernel, ramdisk, fdt
U-Boot: decompress the kernel to 0x40200000
U-Boot: move the ramdisk and the device tree, add bootargs
U-Boot -> Linux: Starting kernel ...
Linux -> init: Run /init
```

```
7309958 bytes read in 18 ms (387.3 MiB/s)
## Loading kernel (any) from FIT Image at 48000000 ...
   Verifying Hash Integrity ... sha256,rsa2048:dev+ OK
     Load Address: 0x40200000
   Verifying Hash Integrity ... sha256+ OK
   Loading Ramdisk to 4d106000, end 4d22884e ... OK
   Loading Device Tree to 000000004d003000, end 000000004d105fff ... OK
Starting kernel ...
```

The signature covers the *configuration*, that is, the hashes of the three elements. If one byte changes, U-Boot returns to its prompt.

## Lab 12: network {#sec-seq-12}

```{.seq caption="Lab 12: DHCP twice, TFTP, NFS" #fig-seq-12}
participants: U-Boot, DHCP, TFTP, Linux, NFS server
U-Boot -> DHCP: who am I?
DHCP --> U-Boot: address, server, file name
U-Boot -> TFTP: Image
TFTP --> U-Boot: blocks, to 0x48000000
U-Boot -> Linux: booti
Linux -> DHCP: the same question (ip=dhcp)
DHCP --> Linux: address
Linux -> NFS server: mount /target, NFS 4.2
NFS server --> Linux: /sbin/init and all other files
```

The address is requested twice because the kernel does not inherit the network state of U-Boot. The network driver and the NFS client must be built into the kernel: a module would be on the file system that one tries to mount.

## Lab 16: Debian and systemd {#sec-seq-16}

This system starts two times differently.

**First start**, `init=/first-boot`: a script executes the second stage of `debootstrap`, that is, the installation scripts of the packages, on the right architecture, then the machine powers off.

**Following starts**: the kernel part is the same as in lab 11. systemd then builds a *graph* and executes in parallel all that does not depend on something else.

```{.seq caption="Lab 16: systemd" #fig-seq-16}
participants: Linux, systemd, udevd, Units, agetty
Linux -> systemd: Run /sbin/init
systemd: mounts /proc, /sys, /run, cgroups
systemd -> Units: sysinit.target
systemd -> udevd: start, replay the events
udevd --> systemd: device ttyAMA0 is present
systemd -> Units: basic.target, multi-user.target
systemd -> agetty: serial-getty@ttyAMA0
agetty: login (automatic: root)
```

Without `udev`, nobody announces `ttyAMA0`, and the login prompt never appears. `systemd-analyze critical-chain` shows what the start really waited for.

## Lab 18: the complete chain {#sec-seq-18}

```{.seq caption="Lab 18: standard boot of U-Boot" #fig-seq-18}
participants: QEMU, U-Boot, Boot partition, Linux, Root partition, BusyBox
QEMU -> U-Boot: u-boot.bin at address 0, device tree at 0x40000000
U-Boot: bootflow scan, virtio disk
U-Boot -> Boot partition: /extlinux/extlinux.conf ?
Boot partition --> U-Boot: menu with two systems
U-Boot -> Boot partition: Image
U-Boot -> Linux: booti, bootargs from the menu
Linux: reads the GPT, looks for PARTLABEL=rootfs
Linux -> Root partition: mount
Root partition -> BusyBox: /sbin/init
BusyBox: network, labd, login
```

```
Scanning bootdev 'virtio-blk#31.bootdev':
** Booting bootflow 'virtio-blk#31.bootdev.part_1' with extlinux
Retrieving file: /Image
append: console=ttyAMA0 root=PARTLABEL=rootfs rootwait rw
Starting kernel ...
[    0.793830] VFS: Mounted root (ext4 filesystem) on device 254:2.
```

U-Boot knows no kernel name: it is the disk that says what to start. This is the interface expected by Debian, Fedora, or Armbian.

## Lab 19: the environment decides {#sec-seq-19}

```{.seq caption="Lab 19: normal, once, and after failures" #fig-seq-19}
participants: Flash, U-Boot, Linux, fw_setenv
Flash -> U-Boot: environment, newest valid copy
U-Boot: bootcount > bootlimit ? altbootcmd : bootcmd
U-Boot: run pick: sel = once, or system
U-Boot -> Linux: run start_linux | start_rescue
Linux: mtdparts=: partitions env and env-redund
fw_setenv -> Flash: changes for the next start
```

The first message of the test is instructive:

```
Loading Environment from Flash...
*** Warning - some problems detected reading environment; recovered successfully
```

The image of the factory contains two identical copies, both marked *active*. U-Boot keeps one, marks the other *obsolete* in the flash, and reports the anomaly. The following starts are silent.

## Lab 20: four ways to start a PC {#sec-seq-20}

`make run-…` | Sequence
---|---
`mbr` | SeaBIOS → our MBR → our boot sector
`uefi` | OVMF → `BOOTX64.EFI` = Linux (EFI stub)
`payload` | OVMF → `BOOTX64.EFI` = U-Boot → `zboot` → Linux
`firmware` | U-Boot → `bootefi` → `BOOTX64.EFI` = Linux

: The four sequences of lab 20 {#tbl-seq-20}

```{.seq caption="Lab 20: UEFI, with and without U-Boot" #fig-seq-20}
participants: OVMF, ESP, U-Boot, Linux
OVMF: SEC, PEI, DXE, BDS
== uefi ==
OVMF -> ESP: LoadImage(BOOTX64.EFI)
ESP -> Linux: EFI stub: memory map, ExitBootServices()
== payload ==
OVMF -> U-Boot: u-boot-payload.efi, ExitBootServices()
U-Boot -> ESP: load bzImage with its own SATA driver
U-Boot -> Linux: zboot: boot_params, e820
== firmware ==
U-Boot -> ESP: load BOOTX64.EFI
U-Boot -> Linux: bootefi: U-Boot plays the role of UEFI
```

[Chapter 8](#ch-uefi) explains the details.

## Finding where it stops {#sec-seq-debug}

Last message | Look at
---|---
Nothing | Power, serial port, position of the first stage, boot mode pins
SPL only | DRAM settings; position of the second stage
`bad CRC, using default environment` | Normal the first time; otherwise position and size
`Starting kernel ...` | Console name; device tree; load address; `earlycon`
`Unable to mount root fs on unknown-block(0,0)` | Disk driver missing, or wrong name in `root=`
`… unknown-block(254,2)` | Disk found: the *file system* driver is missing
`Waiting for root device` | `rootwait`, and the partition does not exist
`No working init found` | Wrong architecture, missing dynamic loader, right `x` missing
`Kernel panic … Attempted to kill init!` | init ended: often a script error

: From the last message to the cause {#tbl-boot-stops}

::: exercises
1. Record the log of your board with times (`picocom` and `ts`, or `grabserial`). Which stage is the longest?
2. In lab 18, replace BusyBox init by the script of lab 09. Which services are lost?
:::
