# The Boot Sequence {#ch-boot}

Between the moment when the power is applied and the first line of your application, control passes through a chain of
programs. Each one is a little larger than the previous one, initializes a little more hardware, and loads the next.

## The chain {#sec-boot-chain}

![Boot stages of a typical Arm board](figures/ch06-chain.pdf){#fig-boot-chain width=100%}

Stage | Where it is | Runs in | Work
---|---|---|---
[Boot ROM]{.idx} (BROM) | In the chip, unchangeable | Internal SRAM | Reads the boot pins or fuses, finds a boot device, loads the first 32 to 512 KB
[SPL]{.idx key="SPL (Secondary Program Loader)"} | Flash, SD card | Internal SRAM | Clocks, power supplies, **DRAM**, then loads the full boot loader
Secure firmware | Flash | Secure world | On 64-bit Arm: Trusted Firmware-A (BL31) stays resident; OP-TEE if needed
[U-Boot]{.idx} | Flash | DRAM | Drivers, environment, commands; loads kernel, device tree, initramfs
Linux | Flash, network | DRAM | Initializes everything again, mounts the root, starts init
[init]{.idx} | Root file system | User space | Starts the services and the application

: Who does what during the boot {#tbl-boot-stages}

Why so many stages? When the chip starts, the external memory does not work: its controller must first be programmed with timings
that depend on the board. The Boot ROM, written before the board existed, cannot know them, and the internal SRAM is too small for a
complete boot loader. The SPL is the smallest program that can solve this problem.

The names change with the vendor (SPL is called *TPL*, *preloader*, *FSBL*, or *BL2* elsewhere), and some chips
hide a stage in a proprietary binary. The principle does not change.

On a PC, the same role is played by the UEFI firmware, then GRUB or systemd-boot. Some Arm and RISC-V boards also use UEFI, and U-Boot
itself can present a UEFI interface.

## What the boot loader gives to the kernel {#sec-boot-handover}

1. The **kernel image**, at an address in RAM.
2. The **[device tree]{.idx}**, a description of the hardware; its address is passed in a register.
3. An optional **[initramfs]{.idx}**, a small file system in memory.
4. The **[kernel command line]{.idx}**, a string of parameters, written in the `/chosen` node of the device tree.

Then it jumps to the kernel and disappears: its memory is reused. (Secure firmware is the exception: it remains, and the kernel calls it
to start the other cores or to switch off the machine. This interface is called [PSCI]{.idx}.)

## What the kernel does {#sec-boot-kernel}

```{.seq caption="From the boot loader to the shell" #fig-boot-seq}
participants: Boot loader, Kernel, init, Services
Boot loader -> Kernel: jump (device tree, command line)
Kernel: MMU, memory, timers, interrupts, console
Kernel: other CPU cores, bus and device drivers
Kernel: unpack the initramfs, or mount root=
Kernel -> init: execute /init or /sbin/init (PID 1)
init: mounts /proc, /sys, network
init -> Services: start
Services --> init: a service dies: restart it
```

The messages can be read on the console, or later with `dmesg`. The numbers in brackets are seconds since the start of the *kernel*: the time
spent before is not counted.

If the kernel cannot mount the root or find a program to start, it stops with one of these two messages:

- `Kernel panic - not syncing: VFS: Unable to mount root fs on unknown-block(0,0)`: the driver of the disk or the file system is
  missing, or `root=` is wrong. `(0,0)` means that the device itself was not found.
- `Kernel panic - not syncing: No working init found`: the root is mounted, but init is absent, not executable, compiled for another
  processor, or its dynamic loader is missing.

## init {#sec-init-role}

PID 1 is special:

- It never ends. If it does, the kernel panics: `Attempted to kill init!`.
- It adopts orphans, the processes whose parent is dead, and must collect their exit status.
- The kernel does not deliver to it signals for which it has no handler, not even `SIGKILL` from its own system.
- It decides what `reboot` and `poweroff` do, and receives `SIGINT` when Ctrl+Alt+Del is pressed.

The kernel tries `/init` in an initramfs, otherwise `/sbin/init`, `/etc/init`, `/bin/init`, and `/bin/sh`. The parameters `rdinit=` and `init=` replace
these names: `init=/bin/sh` gives a shell when nothing else works.
[Chapter 15](#ch-busybox) describes the init of BusyBox; larger systems use systemd.

## The initramfs {#sec-initramfs}

Sometimes the kernel cannot mount the final root file system alone: the driver is a module, stored *in* that file system; or the
partition is encrypted, checked by dm-verity, or on a network that needs a password. The solution is a small temporary root, in memory, whose program
`/init` prepares the real one, then replaces itself.

An initramfs is a [cpio]{.idx} archive, usually compressed. The kernel unpacks it in *rootfs*, a tmpfs that always exists. This solves a chicken-and-egg problem: the module is in the file system, and the file system needs the module. There are two ways to provide it:

- **Separate file**, loaded by the boot loader. It can be changed without recompiling the kernel.
- **Inside the kernel**, with `CONFIG_INITRAMFS_SOURCE`: one file to load and to sign.

`CONFIG_INITRAMFS_SOURCE` accepts a cpio archive, a directory, or a text file that describes the content. The description is practical
because it creates device nodes and sets the owner without root privileges:

```
# type  name          source or target           mode uid gid
dir     /dev                                     755  0   0
nod     /dev/console                             644  0   0  c 5 1
dir     /bin                                     755  0   0
file    /bin/busybox  /home/me/build/busybox     755  0   0
slink   /bin/sh       busybox                    777  0   0
dir     /proc                                    755  0   0
file    /init         /home/me/lab/init          755  0   0
```

A minimal `/init` that switches to a root on a memory card:

```{.sh}
#!/bin/sh
mount -t proc proc /proc
mount -t devtmpfs devtmpfs /dev
mkdir -p /newroot
# The card may need some time to appear.
until [ -b /dev/mmcblk0p2 ]; do sleep 0.1; done
mount -o ro /dev/mmcblk0p2 /newroot
mount --move /dev /newroot/dev
umount /proc
exec switch_root /newroot /sbin/init
```

`switch_root` deletes the content of the initramfs to free the memory, moves the new root to `/`, and executes init **with the same PID 1**: this is
why `exec` is required. A system can also stay in its initramfs for ever; [lab 09](#lab-09) does so.

::: history
The course said that an [initrd]{.idx} "is compiled at the same time as the kernel" and that the kernel executes `/linuxrc`.
An initrd is the ancestor of the initramfs: a complete file system *image* (ext2 for example) copied to a RAM disk, a block
device of fixed size. It was always a separate file. The initramfs replaced it in 2.6; the boot loader parameters are still called
"initrd", whatever the format is. The slide with the example of `/init` also configured the network with `ifconfig` and
removed the redirections of the console: neither is needed.
:::

### initrd, the ancestor {#sec-initrd}

Before Linux 2.6, the same problem was solved with an *[initrd]{.idx}* (initial RAM disk): the image of a complete file system, loaded by the boot loader, and mounted as a block device.

Aspect | initrd | initramfs
---|---|---
Format | Image of a file system (ext2, cramfs…) | cpio archive
Kernel needs | RAM disk driver *and* the driver of this file system | Nothing more: even a kernel without any block device
Memory | The data exist twice: disk and page cache | Once
Size | Fixed (`ramdisk_size=`) | That of the files
First program | `/linuxrc`, *returns* to the kernel | `/init`, PID 1, never returns
Next root | `pivot_root` | `switch_root`

: initrd and initramfs {#tbl-initrd}

::: warning
The old mechanism is about to disappear. Linux 7.3 prints `using deprecated initrd support, will be removed in January 2027` when it starts from such an image. Convert old products to an initramfs.
:::

An initramfs can also be the *only* root of a system, as in [lab 09](#lab-09). The words remain mixed: the option `initrd=`, the QEMU option `-initrd`, and the files `/boot/initrd.img-*` of Debian all designate an initramfs today.

## Boot loaders {#sec-bootloaders}

The chain above uses U-Boot, the usual choice in embedded systems. There are many others, for other situations: [Chapter 7](#ch-bootloaders) compares them, with their licenses and repositories. PCs start differently: see [chapter 8](#ch-uefi). The exact sequence of each system built in the labs is in [chapter 11](#ch-boot-sequences).

::: exercises
1. In the log of [lab 10](#lab-10), find the line where each stage gives control to the next one.
2. Remove `/init` from the initramfs of lab 09 and start it. Which message do you get? What does the kernel try next?
3. Write an `/init` that starts a shell if a file `rescue` exists on a USB stick, and the normal system otherwise.
:::
