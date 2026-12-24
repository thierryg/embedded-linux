# U-Boot {#ch-uboot}

[U-Boot]{.idx}, "the universal boot loader", is started by a few lines of assembly and ends by starting a kernel. Between the two it is almost a small
operating system: drivers, file systems, a network stack, and a command line. It is distributed under the GPL.

## Commands {#sec-uboot-commands}

Press a key during the countdown to get the prompt. `help` lists the commands and `help name` explains one.

Command | Action
---|---
`printenv`, `setenv name value`, `saveenv` | Show, change, save the environment
`run name` | Execute the commands stored in a variable
`bdinfo`, `version` | Memory, addresses, version
`mmc list`, `mmc dev 0`, `part list mmc 0` | Memory cards and partitions
`ls mmc 0:1 /`, `load mmc 0:1 addr file` | Files of FAT or ext4 (`fatload` and `ext4load` are the older forms)
`dhcp`, `tftpboot addr file`, `ping` | Network
`md`, `mw`, `cmp`, `crc32` | Read, write, compare memory (**physical registers too**)
`sf probe`, `sf read`; `nand read`, `ubi` | Serial NOR flash; NAND
`fdt addr`, `fdt print` | Look at or change the device tree
`bootm addr` | Start a FIT or legacy image
`booti kernel initrd fdt` | Start an arm64 or RISC-V `Image`
`bootz kernel initrd fdt` | Start a 32-bit Arm `zImage`
`bootflow scan -b` | Look for an operating system on all devices and start it
`reset`, `poweroff` | 

: Essential U-Boot commands {#tbl-uboot-commands}

Numbers are **hexadecimal** by default: `load … 100000` reads at 1 MB, not at one hundred thousand.

## The environment {#sec-uboot-env}

The environment is a list of `name=value` strings, saved in flash, in a partition, or in a file. Some names have a meaning:

- `bootcmd`: executed after the countdown;
- `bootdelay`: length of the countdown in seconds;
- `bootargs`: the command line of the kernel;
- `ipaddr`, `serverip`, `ethaddr`: network;
- `kernel_addr_r`, `fdt_addr_r`, `ramdisk_addr_r`: recommended load addresses for this board.

```
=> setenv bootargs console=ttyS0,115200 root=/dev/mmcblk0p2 rootwait
=> setenv loadk 'load mmc 0:1 ${kernel_addr_r} Image'
=> setenv loadf 'load mmc 0:1 ${fdt_addr_r} board.dtb'
=> setenv myboot 'run loadk loadf; booti ${kernel_addr_r} - ${fdt_addr_r}'
=> setenv bootcmd run myboot
=> saveenv
```

The single quotes are important: without them `${…}` would be replaced when the variable is *defined*. The dash means "no initramfs". For an
initramfs that is not in a FIT image, U-Boot needs its size: `${ramdisk_addr_r}:${filesize}`.

Linux can also read and change it: this is how an update program tells the boot loader to use the other partition. Storage, partitions, tools, and security are the subject of [chapter 10](#ch-uboot-env).

### Choosing addresses {#sec-uboot-addresses}

Most first failures come from addresses. RAM contains at the same time the compressed image, the decompressed kernel, the device tree, the initramfs, and U-Boot, which
moves itself to the top of the RAM. The areas must not overlap. While preparing [lab 10](#lab-10) we first loaded the image at `0x50000000`:

```
** Reading file would overwrite reserved memory **
Failed to load 'image.itb'
```

The virtual board has 256 MB of RAM from `0x40000000`: the address was the first byte *after* the memory. `bdinfo` shows the banks of memory.

## Standard boot {#sec-uboot-bootstd}

For years every board had its own scripts. *[Standard boot]{.idx}* (`bootstd`) unifies them: U-Boot scans the devices in the order of
`boot_targets`, and looks on each for a known description, for example `/extlinux/extlinux.conf`:

```
label linux
    kernel /Image
    fdt /board.dtb
    append console=ttyS0,115200 root=/dev/mmcblk0p2 rootwait
```

It also starts UEFI programs, which is how binary distributions boot on Arm boards.

## Image formats {#sec-uboot-formats}

**Raw files** (`Image`, `zImage`, `board.dtb`) are simple, but nothing connects them or detects an error.

The **[legacy image]{.idx} (`uImage`)** adds a header of 64 bytes to one file: operating system, architecture, type, compression, load address, entry point,
name, date, and two CRC32 checksums. It is made by `mkimage`, or `make uImage` on 32-bit Arm. It protects against accidents, not against attackers, and is
disabled in secure configurations.

A **[FIT image]{.idx}** (*Flattened Image Tree*) groups several components with strong hashes and signatures in one file. Its description uses
the syntax of device trees:

```{.dts include="10-u-boot/image.its"}
```

One FIT file can contain the device trees of several models of the product, each in its own configuration, and U-Boot chooses the right one.

## Verified boot {#sec-verified-boot}

The principle: the public key is in U-Boot; each image is signed with the private key, on a protected machine; U-Boot refuses an image whose signature is not valid.

```{.seq caption="Signing and verifying a FIT image" #fig-verified}
participants: Signing machine, Flash, U-Boot, Linux
Signing machine -> Flash: image.itb + signature (private key)
Signing machine -> U-Boot: public key, in its control device tree
U-Boot -> Flash: load image.itb
U-Boot: check the signature of the configuration
U-Boot: check the hash of kernel, fdt, ramdisk
U-Boot -> Linux: start, only if all are valid
```

The lab adds one wrong byte to the kernel; U-Boot answers:

```
   Verifying Hash Integrity ... sha256 error!
Bad hash value for 'hash-1' hash node in 'kernel' image node
Bad Data Hash
ERROR -2: can't get kernel image!
```

This protects the kernel only if the rest of the chain is closed too:

1. The Boot ROM must verify U-Boot itself. This uses fuses in the chip, burned once: a mistake makes the board unusable. Practice on boards you
   can lose.
2. The commands of the environment must not be able to bypass the check. The configuration of the lab ignores the saved environment, uses a fixed command, and
   does not accept legacy images:

```{.sh include="10-u-boot/uboot.config"}
```

3. A product must also refuse the interactive prompt (or protect it with a password), since `booti` checks nothing. The lab keeps it, because
   [lab 12](#lab-12) uses it.
4. The kernel must in turn verify the root file system: see [chapter 33](#ch-security).

## Building and porting {#sec-uboot-build}

```
$ make qemu_arm64_defconfig            # one defconfig per board, in configs/
$ make menuconfig
$ make CROSS_COMPILE=aarch64-linux-gnu-
```

Supporting a new board that uses a known SoC means writing a device tree (usually the one of the kernel, with additions in `*-u-boot.dtsi`), a
defconfig, and sometimes a few lines of C. The parameters of the DRAM are the delicate part; the chip maker provides a tool that calculates them.

::: warning
Keep a way to recover before writing the boot loader in flash: a boot switch for the SD card, the USB recovery mode of the Boot ROM, or a JTAG probe. A board
without a valid boot loader does not print anything.
:::

::: exercises
1. In lab 10, stop U-Boot, then use `md` to read the first 64 bytes of the flash at address 0. What is there?
2. Write the variables of an A/B system: `bootcmd` starts slot `${slot}`, and changes the slot after three failures. Which variable must Linux reset?
3. Modify one byte of the *signature*, then one byte of the device tree in `image.itb`. Compare the messages.
:::
