# The Firmware of ARM Boards: Privilege Levels, TF-A, and Boot Chains {#ch-boot-chains}

[Chapter 6](#ch-boot) described the boot in general: a ROM, a small loader, a large loader, the kernel. On a recent ARM or RISC-V system on chip, several other programs run before the kernel, and one of them stays in memory for the life of the machine. This chapter says who they are, why they exist, and gives the complete chain of five families of processors.

::: note
This part and the next one integrate two training courses by Bootlin, *Embedded Linux system development* and *Embedded Linux security* (slides and laboratory guides, December 2026 edition). They are distributed under the [Creative Commons BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) license [@bootlin-embedded; @bootlin-security]; the chapters derived from them have the same license. The text is rewritten, completed, and corrected: [appendix D](#app-bootlin) lists where each subject went and what was changed.
:::

## Privilege levels {#sec-exception-levels}

An application must not be able to change the page tables; the kernel must not be able to read the keys of the payment software. The processor enforces this with levels.

ARMv8-A and v9-A | Name | What runs there | RISC-V equivalent
---|---|---|---
EL0 | User | Applications | U-mode
EL1 | Kernel | Linux; or a trusted OS in the secure world | S-mode
EL2 | Hypervisor | KVM, Xen; or nothing | HS-mode
EL3 | Secure monitor | TF-A BL31 | M-mode (OpenSBI)

: Exception levels of a 64-bit ARM processor, and what corresponds to them in RISC-V {#tbl-el}

ARMv7-A has a different vocabulary: privilege levels PL0 (user), PL1 (kernel) and PL2 (hypervisor), and a *monitor mode* in the secure state. The idea is the same.

A program goes *up* only through an instruction made for this, which jumps to an address chosen by the upper level: `svc` calls the kernel, `hvc` the hypervisor, `smc` ([secure monitor call]{.idx}) the monitor. On RISC-V, `ecall` does all three, depending on the current level.

The processor starts at the highest level. The first programs therefore have all the rights, and each stage gives some up before it starts the next one. Linux is started at EL2 when possible: it can then offer virtualization with KVM.

## Why a firmware remains in memory {#sec-psci}

How does the kernel start the second core, or switch the board off? In the past, each platform of the kernel had its own code. On 64-bit ARM, the kernel asks the firmware, with a standard interface called [PSCI]{.idx} (Power State Coordination Interface): `CPU_ON`, `CPU_OFF`, `CPU_SUSPEND`, `SYSTEM_OFF`, `SYSTEM_RESET`. The device tree says so:

```dts
psci {
	compatible = "arm,psci-1.0";
	method = "smc";
};
```

```{.seq caption="The kernel starts a second core through the firmware" #fig-psci}
participants: Linux on core 0 (EL1 or EL2), TF-A BL31 (EL3), Core 1
Linux on core 0 (EL1 or EL2) -> TF-A BL31 (EL3): smc CPU_ON, core 1, entry address
TF-A BL31 (EL3): checks the request
TF-A BL31 (EL3) -> Core 1: power, clock, reset
Core 1 -> TF-A BL31 (EL3): starts at EL3
TF-A BL31 (EL3) -> Core 1: goes down to the level of Linux, jumps to the entry address
TF-A BL31 (EL3) --> Linux on core 0 (EL1 or EL2): SUCCESS
```

RISC-V has the same division of work. The interface is the [SBI]{.idx} (Supervisor Binary Interface), and its usual implementation, [OpenSBI]{.idx}, runs in M-mode: timer, interrupts between cores, start of cores (the *HSM* extension, for *Hart State Management*), reset. OpenSBI is built in three ways: `fw_payload` contains the next stage, `fw_jump` jumps to a fixed address, `fw_dynamic` receives the address from the previous stage; the last one is the usual choice behind U-Boot SPL.

## TF-A and its stages {#sec-tfa}

[TF-A]{.idx} (Trusted Firmware-A) is the reference firmware for Cortex-A processors. Its stages have numbers which appear in every log and every makefile:

Stage | Level | Role | Often replaced by
---|---|---|---
BL1 | EL3 | First code, in ROM | The ROM of the SoC manufacturer
BL2 | EL3 or secure EL1 | Initializes the DRAM, loads the others | U-Boot SPL
BL31 | EL3 | The part that stays: PSCI, switch between worlds | —
BL32 | Secure EL1 | Trusted OS, optional: [OP-TEE]{.idx} | SP_MIN on 32 bits
BL33 | EL2 or EL1, normal world | The ordinary boot loader | U-Boot, UEFI, or directly Linux

: Stages of Trusted Firmware-A {#tbl-tfa}

Many platforms use only BL31, because U-Boot SPL does the work of BL2. On 32-bit ARMv7, there is no BL31: the resident monitor is BL32, either the minimal `SP_MIN` supplied by TF-A, or OP-TEE.

BL2 loads the other stages from a single file, the [FIP]{.idx} (Firmware Image Package), in which each image has an identifier. `fiptool` reads and changes it:

```
$ fiptool info fip.bin
$ fiptool unpack fip.bin --out fip.d
$ fiptool update --nt-fw u-boot-nodtb.bin fip.bin     # replaces only BL33
```

A build says for which platform, and where the other stages are:

```
$ make CROSS_COMPILE=aarch64-linux-gnu- PLAT=imx93 bl31           # only the resident part
$ make CROSS_COMPILE=arm-linux-gnueabihf- ARCH=aarch32 ARM_ARCH_MAJOR=7 PLAT=stm32mp1 \
       AARCH32_SP=sp_min DTB_FILE_NAME=stm32mp157a-dk1.dtb STM32MP_SDMMC=1 \
       BL33=../u-boot/u-boot-nodtb.bin BL33_CFG=../u-boot/u-boot.dtb all fip
```

::: warning
The firmware and the device tree must agree on the memory. BL31 and OP-TEE occupy areas of the DRAM that the kernel must not touch: they appear in `/reserved-memory`, written by hand or added by U-Boot. An omission gives a machine that boots and then stops with an external abort, sometimes days later.
:::

## Five complete chains {#sec-five-chains}

![From the ROM to the kernel on five families of processors](figures/ch27-chains.pdf){#fig-five-chains width=100%}

### Texas Instruments AM335x (Cortex-A8, 32 bits)

The simplest chain. The ROM reads a FAT partition and looks for a file called `MLO`: it is U-Boot SPL with a small header (address, size). It has to fit in the internal SRAM: 109 KiB are available on this chip. SPL initializes the DRAM and loads `u-boot.img` from the same partition. The partition table is MBR; the partition must have the type `0x0c` (FAT32 LBA) and the *active* flag.

### NXP i.MX6 (Cortex-A9, 32 bits)

The ROM knows no file system: it reads a raw image, 1 KiB from the beginning of the SD card, and it reads in it a table (the *DCD*) of registers to write, which can initialize the DRAM without any code. Mainline U-Boot rather uses an SPL at 1 KiB and `u-boot.img` at 69 KiB.

### ST STM32MP1 (Cortex-A7, 32 bits, with a Cortex-M4)

The ROM reads a GPT table and looks for a partition *named* `fsbl1`; if its content is invalid, it takes `fsbl2`. There it finds TF-A BL2 with an STM32 header. BL2 initializes the DRAM and reads the partition `fip`, which contains the monitor (`SP_MIN` or OP-TEE), U-Boot, and their device trees. Having two copies of the first stage is what makes an update of this stage possible without risk.

### NXP i.MX8M and i.MX9 (Cortex-A53 or A55, 64 bits)

A single raw file, `flash.bin`, at a fixed offset: 33 KiB on the i.MX8M Quad and Mini, 32 KiB on the i.MX8M Nano, Plus, and the i.MX93. On the i.MX93 it contains, in order: a container signed by NXP with the firmware of the security processor (ELE, *EdgeLock Enclave*), the SPL with the firmware for the training of the LPDDR4 memory (binary files supplied by NXP), then a second container with BL31, OP-TEE if it is used, and U-Boot. The *binman* tool of U-Boot assembles it from a description in the device tree.

### Texas Instruments AM62x (4 Cortex-A53, 64 bits, with a Cortex-R5)

The application processor is not the one that starts. The ROM loads `tiboot3.bin` into a **Cortex-R5**: it contains a 32-bit SPL and the firmware of the security controller (*TIFS*). The R5 initializes the DRAM, and then loads `tispl.bin`, which contains BL31, OP-TEE, the *device management* firmware, and a 64-bit SPL. It starts the Cortex-A53, which executes BL31, then SPL, which loads `u-boot.img`. **Two compilers** are therefore necessary: 32 bits for the R5, 64 bits for the rest.

Family | Where the ROM reads | Files | Table
---|---|---|---
AM335x | FAT partition, active | `MLO`, `u-boot.img` | MBR
i.MX6 | Raw, 1 KiB | `SPL`, then `u-boot.img` at 69 KiB | MBR, or GPT with care
STM32MP1 | GPT partitions by name | `fsbl1`, `fsbl2`, `fip` | GPT
i.MX93 | Raw, 32 KiB | `flash.bin` | GPT or MBR, first partition after 8 MiB
AM62x | FAT partition, active | `tiboot3.bin`, `tispl.bin`, `u-boot.img` | MBR

: What the ROM expects on an SD card {#tbl-rom-expects}

::: warning
A GPT table occupies the first 34 sectors, that is 17 KiB. An image at 32 KiB does not touch it, but an image at 1 KiB or 8 KiB destroys it. For these processors, use an MBR, or move the table of entries with `sgdisk --move-main-table`, which `parted` cannot do.
:::

## Recovering a board that does not start {#sec-recovery}

The ROM of nearly every SoC can receive the first program through USB or the serial port, when no storage contains a valid image, or when the boot switches ask for it. A board is therefore almost never lost, as long as this mode has not been closed by a fuse.

Tool | Processors | Remark
---|---|---
[uuu]{.idx} | NXP i.MX | From NXP; also writes the eMMC
STM32CubeProgrammer | ST | From ST, proprietary
`dfu-util` | Many | Standard USB DFU protocol; also spoken by U-Boot
`sunxi-fel` | Allwinner | Community project
`rkdeveloptool` | Rockchip | Open source
[snagboot]{.idx} | AM335x, AM62x, i.MX, STM32MP, SAM, Allwinner, … | From Bootlin, one tool for all vendors

: Recovery through the ROM {#tbl-recovery}

Snagboot has two parts. `snagrecover` uses the ROM to start a U-Boot in memory, from a description of the files to send; `snagflash` then speaks to this U-Boot, by DFU, USB mass storage, or fastboot, to write the storage:

```
$ snagrecover --list-socs
$ snagrecover -s am625 -f my-board.yaml
$ snagflash -P ums -s system.img -b /dev/sdX
```

In a factory, this method avoids programming the memories before they are soldered. When U-Boot already works, no other tool is needed: `ums 0 mmc 0` presents the whole eMMC to the PC as a USB disk, and `dfu 0 mmc 0` receives files.

## Reading and writing storage from U-Boot {#sec-uboot-storage-commands}

Commands | Use
---|---
`mmc list`, `mmc dev 1`, `mmc info`, `mmc part` | Devices, selection, information, partitions
`mmc read 0x82000000 0x800 0x100` | Raw read, in blocks of 512 bytes, **in hexadecimal**
`mmc write`, `mmc erase` | Raw write, erase
`mmc dev 0 1` | Hardware boot partition 1 of the eMMC
`mmc partconf`, `mmc bootbus` | Which partition the ROM reads
`ls mmc 0:1 /boot`, `load mmc 0:1 ${kernel_addr_r} /boot/Image` | Any known file system
`sf probe`, `sf read`, `sf update` | SPI NOR flash
`mtd list`, `mtd read`, `nand bad` | NAND and other MTD devices
`ubi part`, `ubifsmount`, `ubifsload` | UBI volumes
`usb start`, `usb storage` | USB disks

: Storage commands of U-Boot {#tbl-uboot-storage}

`$filesize` contains the size of the last file loaded, in hexadecimal. This writes a raw file received from the network into the first hardware partition of an eMMC, without writing too much:

```
=> tftp ${loadaddr} flash.bin
=> setexpr blocks ${filesize} + 0x1ff
=> setexpr blocks ${blocks} / 0x200
=> mmc dev 0 1
=> mmc write ${loadaddr} 0x0 ${blocks}
```

The addresses must be chosen so that nothing overlaps. The kernel decompresses itself, or is copied, and an arm64 `Image` takes 20 to 40 MB: a device tree placed 32 MB after the kernel can be overwritten. The variables `kernel_addr_r`, `fdt_addr_r` and `ramdisk_addr_r` of the board already have good values; use them instead of numbers copied from an example. For `booti` with a compressed `Image.gz`, `kernel_comp_addr_r` and `kernel_comp_size` reserve an area for the decompression.

A variable that contains commands is written between single quotes, so that the `${…}` are replaced when it is executed, not when it is defined:

```
=> setenv load_k 'load mmc 1:1 ${kernel_addr_r} Image'
=> setenv load_d 'load mmc 1:1 ${fdt_addr_r} board.dtb'
=> setenv mmc_boot 'if run load_k load_d; then booti ${kernel_addr_r} - ${fdt_addr_r}; fi'
=> setenv bootcmd 'run mmc_boot; run net_boot'
```

::: exercises
1. Your board displays `NOTICE:  BL31: v2.15` and then nothing. Which stages worked, and what are the first two things to check?
2. Why can the i.MX93 not use an MBR partition that starts at sector 63, as was usual in the past?
3. Make a table of the chain of the board you use: for each stage, its name, the memory in which it runs, the level, the source repository, and its license. Which stages can you not rebuild?
:::
