# The U-Boot Environment, from the Factory to Linux {#ch-uboot-env}

The [environment]{.idx key="U-Boot!environment"}, sometimes called the *context* of U-Boot, decides what the board starts. This chapter answers four questions: where to store it, how to change it, how to reach it from Linux, and how to avoid losing the board. [Lab 19](#lab-19) executes everything.

## What is stored {#sec-env-format}

Part | Size | Content
---|---:|---
CRC-32 | 4 bytes | Checksum of the data
Flag | 1 byte | Only with a redundant copy: a counter, or on NOR flash *active* / *obsolete*
Data | The rest of `CONFIG_ENV_SIZE` | `name=value`, each ended by a zero byte; an empty string ends the list

: Format of the environment {#tbl-env-format}

At the start, U-Boot computes the checksum. If it is wrong, U-Boot displays `*** Warning - bad CRC, using default environment` and takes the values compiled into its binary. Consequence: **a new U-Boot does not change the values already saved**. After an update, the old `bootcmd` remains until `env default -a` followed by `saveenv`.

```{.seq caption="Which environment does U-Boot use?" #fig-env-load}
participants: U-Boot, Copy 1, Copy 2, RAM
U-Boot -> Copy 1: read, check the CRC
U-Boot -> Copy 2: read, check the CRC
U-Boot: both valid: the flag tells the newest
U-Boot: one valid: use it
U-Boot: none valid: default values
U-Boot -> RAM: import into a hash table
RAM: setenv changes only this copy
U-Boot -> Copy 1: saveenv writes the older copy
```

## Where to store it {#sec-env-location}

`make menuconfig`, menu *Environment*. Several locations can be enabled; U-Boot tries them in the order of the board.

Option | Location | Main parameters
---|---|---
`ENV_IS_IN_MMC` | Fixed offset of an SD card or eMMC, or an eMMC boot partition | `ENV_OFFSET`, `ENV_OFFSET_REDUND`, `ENV_MMC_EMMC_HW_PARTITION`
`ENV_IS_IN_SPI_FLASH` | SPI NOR | `ENV_OFFSET`, `ENV_SECT_SIZE`
`ENV_IS_IN_FLASH` | Parallel NOR | `ENV_ADDR`, `ENV_ADDR_REDUND`
`ENV_IS_IN_NAND` | Raw NAND | `ENV_OFFSET`, `ENV_RANGE` (reserve for bad blocks)
`ENV_IS_IN_UBI` | UBI volume | `ENV_UBI_PART`, `ENV_UBI_VOLUME`
`ENV_IS_IN_FAT`, `ENV_IS_IN_EXT4` | File `uboot.env` | Interface, partition, name
`ENV_IS_IN_EEPROM` | I2C EEPROM | Address, offset
`ENV_IS_NOWHERE` | None: always the default values | Nothing to write, nothing to attack

: Locations of the environment {#tbl-env-location}

::: tip
Raw eMMC or SPI NOR with `ENV_REDUNDANT` is the best choice for a product. A file in a FAT partition is easy to edit on a PC, but FAT has no journal. For a device with verified boot, prefer `NOWHERE`, or limit what can be changed ([below](#sec-env-security)).
:::

## The partitions to create {#sec-uboot-partitions}

The first question is *where the Boot ROM looks*, and only the manual of the SoC answers it. Examples from the documentation of U-Boot 2026.10:

SoC | First stage on an SD card | Command
---|---|---
i.MX6 | 1 KB | `dd if=SPL of=/dev/sdX bs=1k seek=1`
Some i.MX8 | 32 KB | `dd if=flash.bin of=/dev/sdX bs=1k seek=32`
Allwinner | 8 KB (or 128 KB) | `dd if=u-boot-sunxi-with-spl.bin of=/dev/sdX bs=1k seek=8`
Rockchip | 32 KB (sector 64) | `dd if=u-boot-rockchip.bin of=/dev/sdX seek=64`
TI AM62 | File `tiboot3.bin` in a FAT partition | `cp`
STM32MP1 | GPT partitions named `fsbl1`, `fsbl2`, then `fip` | `dd` to each partition

: Where the first stage goes {#tbl-bootrom-offset}

### SD card or eMMC {#sec-part-emmc}

![Layout of an eMMC for a product with two systems](figures/ch07-emmc.pdf){#fig-emmc-layout width=100%}

Content | Position | Size | Remarks
---|---|---|---
SPL + U-Boot | Fixed by the ROM | 4 MB reserved | On eMMC, rather `mmcblk0boot0` and `boot1`: separate, can be write-protected
Environment | 4 MB | 128 KB | Outside any file system
Copy | 4 MB + 512 KB | 128 KB | In another erase block
`boot-a`, `boot-b` | From 8 MB | 64 MB each | FIT image, or kernel and device tree
`rootfs-a`, `rootfs-b` | | As needed + 50 % | SquashFS or ext4, read-only
`data` | | The rest | ext4 or F2FS

: Partitions for U-Boot, its environment, and two systems {#tbl-emmc-layout}

```
label: gpt
first-lba: 8192
name=uboot-env,        start=8192,  size=256, type=3DE21764-95BD-54BD-A5C3-4ABE786F38A8
name=uboot-env-redund, start=9216,  size=256, type=3DE21764-95BD-54BD-A5C3-4ABE786F38A8
name=boot-a,           start=16384, size=64M
name=boot-b,                        size=64M
name=rootfs-a,                      size=512M
name=rootfs-b,                      size=512M
name=data
```

This is an input file of `sfdisk`. Giving the environment its own partitions is not required by U-Boot, which uses the offsets, but it prevents another tool from using this space, and Linux can designate it by name:

```
CONFIG_ENV_IS_IN_MMC=y
CONFIG_ENV_OFFSET=0x400000          # 8192 * 512
CONFIG_ENV_REDUNDANT=y
CONFIG_ENV_OFFSET_REDUND=0x480000   # 9216 * 512
CONFIG_ENV_SIZE=0x20000             # 128 KiB
```

### NOR and NAND {#sec-part-mtd}

There is no partition table on raw flash: the division is described in the device tree (`fixed-partitions`) or on the command line of the kernel. Each area begins at an erase block, and **the environment must have its own erase blocks**: changing one byte erases the complete block. On NAND, add reserve blocks, or put the environment in a UBI volume.

```{.dts}
partitions {
        compatible = "fixed-partitions";
        #address-cells = <1>;
        #size-cells = <1>;
        partition@0      { label = "u-boot";     reg = <0x000000 0x100000>; read-only; };
        partition@100000 { label = "env";        reg = <0x100000 0x010000>; };
        partition@110000 { label = "env-redund"; reg = <0x110000 0x010000>; };
        partition@120000 { label = "ubi";        reg = <0x120000 0xee0000>; };
};
```

In the lab, the same description is given by U-Boot itself, in `bootargs`:

```
mtdparts=0.flash:64m(u-boot)ro,256k(env),256k(env-redund),-(spare)

# cat /proc/mtd
dev:    size   erasesize  name
mtd0: 04000000 00040000 "u-boot"
mtd1: 00040000 00040000 "env"
mtd2: 00040000 00040000 "env-redund"
mtd3: 03f80000 00040000 "spare"
```

## Changing it at the U-Boot prompt {#sec-env-prompt}

Command | Effect
---|---
`printenv [name]` | Display
`setenv name value`; `setenv name` | Define; delete. In RAM only
`editenv name` | Edit the existing value
`saveenv` | Write to storage
`env default -a`; `env default name` | Return to the compiled values
`env info` | Origin, validity, storage
`env export -t $addr`; `env import -t $addr $filesize` | Convert to text and back
`env erase` | Erase the storage
`run name` | Execute the content of a variable

: Environment commands {#tbl-env-commands}

A useful method for development: a text file on the card, read at each start.

```
=> setenv loadenv 'load mmc 0:1 $loadaddr uEnv.txt && env import -t $loadaddr $filesize'
=> setenv bootcmd 'run loadenv; run bootcmd2'
```

Typical changes:

```
=> setenv bootargs "${bootargs} loglevel=8 initcall_debug"      # more messages, once
=> setenv bootargs "${bootargs} init=/bin/sh"                   # forgotten password
=> setenv bootcmd 'run netboot'; saveenv                        # permanent
```

## Setting it in the factory {#sec-env-factory}

**In the sources.** The default values come from a text file, `board/<vendor>/<board>/<name>.env`, selected by `CONFIG_ENV_SOURCE_FILE`. This is better than the old macros `CFG_EXTRA_ENV_SETTINGS`.

**As an image.** `mkenvimage` converts a text file to the binary format. The option `-r` adds the flag byte, and must be present if and only if U-Boot uses the redundant format.

```
$ make u-boot-initial-env                     # the compiled values, as text
$ mkenvimage -r -s 0x20000 -o env.bin env.txt
$ dd if=env.bin of=/dev/sdX bs=1K seek=4096 conv=notrunc
$ dd if=env.bin of=/dev/sdX bs=1K seek=4608 conv=notrunc
```

The environment of the lab:

```{.sh include="19-uboot-env/factory-env.txt"}
```

## Access from Linux {#sec-env-linux}

Two commands exist: [`fw_printenv`]{.idx key="fw_printenv"} and [`fw_setenv`]{.idx key="fw_setenv"}. They know neither the board nor U-Boot: a file, `/etc/fw_env.config`, tells them where the environment is. One line per copy:

```
# device              offset    size     [erase size] [blocks]
/dev/mtd1             0x0       0x40000  0x40000             # flash (lab 19)
/dev/mtd2             0x0       0x40000  0x40000
```

```
/dev/mmcblk0          0x400000  0x20000                      # eMMC, fixed offsets
/dev/mmcblk0          0x480000  0x20000
```

Size and offset must be *exactly* those of the U-Boot configuration. Otherwise the checksum is wrong, and the tools announce it or present default values.

### Read-only or read-write {#sec-env-ro-rw}

The rights are those of the device file, and of the partition.

Wanted | Means
---|---
Nobody writes, not even root | Partition `read-only` in the device tree or `ro` in `mtdparts`; `/sys/block/mmcblk0boot0/force_ro` = 1 (default, root can change it); permanent protection of the eMMC
A service reads | Group and mode of the device: `chgrp labd /dev/mtd1; chmod 640 /dev/mtd1`, or a `udev` rule
Only the update program writes | Root, or a dedicated group with mode 660
U-Boot does not accept everything | `CONFIG_ENV_WRITEABLE_LIST`

: Controlling access to the environment {#tbl-env-access}

The result in the lab:

```
# su -s /bin/sh labd -c 'fw_printenv -n system'
linux
# su -s /bin/sh labd -c 'fw_setenv system rescue'
Error storing the env
# echo x > /dev/mtd0
-sh: can't create /dev/mtd0: Permission denied
```

### Changing the next start {#sec-env-next-boot}

```
# fw_setenv once rescue                      # another system, one time
# fw_setenv extra_args loglevel=4            # one more kernel parameter
# reboot
```

Several variables must change *together*: use a file. A script that calls `fw_setenv` three times can be interrupted between two calls.

```
# printf 'system=b\nupgrade_available=1\nbootcount=0\n' > /tmp/e
# fw_setenv -s /tmp/e
```

```{.seq caption="A choice valid for one start" #fig-env-once}
participants: Application, fw_setenv, Flash, U-Boot, Linux
Application -> fw_setenv: once=rescue
fw_setenv -> Flash: write the older copy, then its flag
Application -> Linux: reboot
Linux -> U-Boot: reset
U-Boot -> Flash: read the newest copy
U-Boot -> Flash: once is erased, saveenv
U-Boot -> Linux: start the rescue system
Linux -> U-Boot: next reset: the normal system
```

### Automatic return after a failed update {#sec-bootcount}

With `CONFIG_BOOTCOUNT_LIMIT`, U-Boot increments [`bootcount`]{.idx key="bootcount"} at each start. When it exceeds `bootlimit`, U-Boot executes `altbootcmd` in place of `bootcmd`. The counter is stored in the environment, a register that survives a reset, an RTC, an EEPROM, or a file. In the environment it is only counted while `upgrade_available` is 1, so as not to wear the flash.

```{.seq caption="An update that does not start" #fig-bootcount}
participants: Update program, U-Boot, New system, Old system
Update program -> U-Boot: system=b, upgrade_available=1, bootcount=0, reset
U-Boot: bootcount = 1
U-Boot -> New system: start
New system --> U-Boot: kernel panic, panic=2, reset
U-Boot: bootcount = 2
U-Boot -> New system: start
New system --> U-Boot: kernel panic, reset
U-Boot: bootcount = 3 > bootlimit = 2
U-Boot -> Old system: altbootcmd
```

If the new system works, *it* must confirm, after having tested its own functions: `fw_setenv upgrade_available 0`. A kernel that hangs without a panic does not restart alone: a hardware watchdog, started by U-Boot, is indispensable.

## The projects {#sec-env-projects}

Project | Repository | License | Description
---|---|---|---
U-Boot `tools/env` | `https://git.u-boot-project.org/u-boot/u-boot.git` | GPL-2.0+ | The original `fw_printenv` and `fw_setenv`: `make envtools`
[libubootenv]{.idx} | `https://github.com/sbabic/libubootenv` | LGPL-2.1+ | A library *and* the two commands [@libubootenv]; usable from a proprietary program; YAML configuration for several environments. Default in Yocto and Debian (`libubootenv-tool`)
dt-utils (`barebox-state`) | `https://git.pengutronix.de/cgit/tools/dt-utils` | GPL-2.0 | The equivalent for Barebox: *state* variables described in the device tree
[RAUC]{.idx} | `https://github.com/rauc/rauc` | LGPL-2.1 | A/B updates. Calls `fw_setenv` for `BOOT_ORDER` and `BOOT_x_LEFT`
[SWUpdate]{.idx} | `https://github.com/sbabic/swupdate` | GPL-2.0 | Updates; uses libubootenv; the same author
[Mender]{.idx} | `https://github.com/mendersoftware/mender` | Apache-2.0 | Updates with a server; uses the variables `mender_boot_part` and `upgrade_available`
u-boot-menu | `https://salsa.debian.org/debian/u-boot-menu.git` | GPL-2.0+ | Debian: generates `extlinux.conf` at each kernel update; no access to the environment
grub-editenv | GRUB sources | GPL-3.0+ | The equivalent for GRUB: `grubenv`
efibootmgr | `https://github.com/rhboot/efibootmgr` | GPL-2.0+ | The equivalent for UEFI: `BootNext`

: Projects that access the boot loader settings from Linux {#tbl-env-projects}

From a program, with libubootenv:

```{.c}
#include <stddef.h>
#include <libuboot.h>        /* does not include stddef.h itself */

/* set_next_system - choose the system of the next start. Returns 0 on success. */
int set_next_system(const char *name)
{
        struct uboot_ctx *ctx;
        int err = libuboot_initialize(&ctx, NULL);

        if (err)
                return err;
        err = libuboot_read_config(ctx, "/etc/fw_env.config");
        if (!err)
                err = libuboot_open(ctx);        /* reads and checks the copies */
        if (!err) {
                err = libuboot_set_env(ctx, "once", name);
                if (!err)
                        err = libuboot_env_store(ctx);
                libuboot_close(ctx);
        }
        libuboot_exit(ctx);
        return err;
}
```

Compile with `-lubootenv`. The function was compiled against version 0.3.7; the labs use the commands.

## Security {#sec-env-security}

Whoever can write the environment can start their own code: `bootcmd` is a script, and `init=/bin/sh` gives a root shell. Signing the kernel is useless if the environment allows another one to be started.

1. `CONFIG_ENV_WRITEABLE_LIST=y`: only the variables declared with the flag `w` in `CONFIG_ENV_FLAGS_LIST_STATIC` can be read from storage; the others keep the compiled values.
2. Put the kernel parameters in the signed FIT image, or in `CONFIG_CMDLINE` with `CMDLINE_FORCE`.
3. Close the prompt: `CONFIG_BOOTDELAY=-2`, or a password (`CONFIG_AUTOBOOT_KEYED`), and disable the commands that you do not use.

::: warning
Test the power failure: a script that calls `fw_setenv` in a loop, and a relay that cuts the power at random. With one copy, a cut during the write loses the environment. With two, the previous state remains.
:::

::: exercises
1. Do [lab 19](#lab-19), then erase the first copy with `flash_erase /dev/mtd1 0 0`. What does U-Boot say at the next start? What does `fw_printenv` say?
2. Add the variable `once` to a board of yours that starts with `extlinux.conf`.
3. Store `bootcount` elsewhere than in the environment. Which options does your SoC offer?
:::
