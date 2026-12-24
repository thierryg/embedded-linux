# Boot Loaders Compared {#ch-bootloaders}

"Boot loader" designates programs with very different roles. Before comparing them, put each one in its place.

## Four families {#sec-bl-families}

Family | Role | Examples
---|---|---
Silicon initialization | Starts the DRAM and the clocks; small; depends on the chip | U-Boot SPL, TF-A BL2, at91bootstrap, coreboot, Intel FSP
Secure runtime | Stays in memory while Linux runs; offers PSCI or SBI | TF-A BL31, OpenSBI
General boot loader | Drivers, file systems, network, commands; loads Linux | U-Boot, Barebox, RedBoot, EDK II
Boot manager | Chooses a system; relies on a firmware already present | GRUB, systemd-boot, Limine, Syslinux

: Families of boot programs {#tbl-bl-families}

A real board combines several: Boot ROM → SPL → TF-A → U-Boot → Linux, or on a PC, UEFI → GRUB → Linux.

## The projects {#sec-bl-projects}

### U-Boot

*Das U-Boot* was started by Wolfgang Denk (PPCBoot, 2000) and is present on nearly all embedded boards. A release every three months, more than 1,500 board configurations in version 2026.10. It uses the device tree and the driver model of the kernel, verifies signatures, starts UEFI programs, and is scriptable. Weaknesses: a large configuration, an environment that is easy to misuse, and
manufacturers who ship old, modified versions.

### Barebox

[Barebox]{.idx} is a fork of U-Boot made in 2007 ("U-Boot v2") by Pengutronix [@barebox]. Its interface resembles a Linux system: devices in `/dev`, `mount`, `cp`, scripts in files under `/env`. One binary can serve several boards. *Bootchooser* and the *state* framework offer robust A/B selection with redundancy on power loss, which U-Boot only obtains with scripts. Weakness: fewer boards and a smaller community.

### RedBoot

[RedBoot]{.idx} (*Red Hat Embedded Debug and Bootstrap*) is built on the eCos real-time system [@redboot]. It loads by serial port (X/Y-modem) or TFTP, manages the flash with FIS (*Flash Image System*), a small directory of images, and contains a GDB stub: one can debug the board without a probe. It equipped many routers and Arm boards around 2000 to 2010. It is no longer a choice for a new design: no device tree in its usual versions, no signature, few new boards.

```
RedBoot> load -r -b 0x80041000 vmlinux.gz
RedBoot> fis create kernel
RedBoot> fconfig                   # startup script
RedBoot> exec -c "console=ttyS0,115200"
```

### Qi

[Qi]{.idx} was written by Openmoko in 2008 for its FreeRunner phone, against the growth of U-Boot. Its principle: *a boot loader has one job*. No commands, no menu, no network, no display: it initializes the memory, looks for a kernel in a fixed list of places (SD card, then NAND), and starts it. Everything else, even the choice of system, is the task of a small Linux. The project stopped with the phone; the principle survives in the falcon mode of U-Boot and in LinuxBoot.

### GRUB, systemd-boot, Syslinux, Limine

[GRUB]{.idx} 2 is a complete boot manager for PCs and servers, with a scripting language and many file systems. [systemd-boot]{.idx} only starts EFI programs from the EFI system partition; it counts the attempts to start and is well suited to an x86 device with A/B updates. [Syslinux]{.idx} (with Isolinux, Pxelinux, Extlinux) is simple, but its last stable version, 6.03, dates from 2014; its configuration format lives on in U-Boot as `extlinux.conf`. Limine is a recent boot manager for BIOS and UEFI.

### Firmware: coreboot, EDK II, TF-A, OpenSBI

[coreboot]{.idx} replaces the proprietary firmware of some x86 and Arm machines: it initializes the hardware and gives control to a *payload* (SeaBIOS, EDK II, U-Boot, or a Linux kernel). [EDK II]{.idx} is the reference implementation of UEFI. [TF-A]{.idx} is the firmware of the Arm secure world, and [OpenSBI]{.idx} its counterpart in RISC-V machine mode.

### Specialized ones

- **at91bootstrap**: small first stage for Microchip SAM processors; it can start Linux directly.
- **[Little Kernel]{.idx} (LK)**: small kernel, basis of the boot loader of many Android phones (Qualcomm, MediaTek).
- **[MCUboot]{.idx}**: secure boot and updates for microcontrollers (Zephyr, Mbed); not for Linux, but often on the second core of the same SoC.
- **wolfBoot**: secure boot for microcontrollers and some SoCs; GPL or commercial license.
- **[Petitboot]{.idx}, LinuxBoot**: a small Linux as boot loader, which starts the final one with [kexec]{.idx}.
- **Historical**: Blob and Bootldr (Arm, StrongARM handhelds), [uMon]{.idx} (Arm, PowerPC, MIPS, SuperH, x86), PMON, YAMON, CFE (MIPS), LILO (x86): found on old equipment only.

## License and repository {#sec-bl-repos}

Project | License | Official repository | Last release seen
---|---|---|---
U-Boot | GPL-2.0+ | `https://git.u-boot-project.org/u-boot/u-boot.git` | 2026.10
Barebox | GPL-2.0 | `https://git.pengutronix.de/git/barebox`; `https://github.com/barebox/barebox` | 2026.12.0
RedBoot | GPL-2.0+ with the eCos exception | CVS of `https://ecos.sourceware.org` | eCos 3.0 (2009)
Qi | GPL-2.0+ | was `git.openmoko.org/git/qi.git` | stopped
GRUB | GPL-3.0+ | `https://git.savannah.gnu.org/git/grub.git` | 2.14
systemd-boot | LGPL-2.1+ | `https://github.com/systemd/systemd` | 263
Syslinux | GPL-2.0+ | `https://git.kernel.org/pub/scm/boot/syslinux/syslinux.git` | 6.03
Limine | BSD-2-Clause | `https://github.com/limine-bootloader/limine` | 12.12.0
coreboot | GPL-2.0 | `https://review.coreboot.org/coreboot.git` | 26.12
EDK II | BSD-2-Clause-Patent | `https://github.com/tianocore/edk2` | stable202611
TF-A | BSD-3-Clause | `https://git.trustedfirmware.org/TF-A/trusted-firmware-a.git` | 2.16.0
OpenSBI | BSD-2-Clause | `https://github.com/riscv-software-src/opensbi` | 1.9
at91bootstrap | MIT | `https://github.com/linux4sam/at91bootstrap` | 4.0.14
Little Kernel | MIT | `https://github.com/littlekernel/lk` | no releases
MCUboot | Apache-2.0 | `https://github.com/mcu-tools/mcuboot` | 2.5.0
wolfBoot | GPL / commercial | `https://github.com/wolfSSL/wolfBoot` | 2.10.0
Petitboot | GPL-2.0 | `https://github.com/open-power/petitboot` | 1.15

: Licenses and repositories, December 2026 {#tbl-bl-repos}

The tags were read from the repositories in December 2026, except for Qi, whose server no longer answers correctly, Barebox at Pengutronix, which refused our connection (its GitHub copy answered), and RedBoot, which uses CVS. Check the license in the version that you ship.

## Comparison {#sec-bl-compare}

Criterion | U-Boot | Barebox | GRUB 2 | systemd-boot | EDK II | RedBoot | Qi
---|---|---|---|---|---|---|---
Initializes DRAM | Yes (SPL) | Yes (PBL) | No | No | With vendor code | Yes | Yes
Arm, RISC-V | Yes | Yes | With UEFI | With UEFI | Yes | Arm | 1 family
x86 | Yes | As EFI program | Yes | UEFI | Yes | Old | No
Device tree | Yes | Yes | Passes it | Passes it | Yes | No | No
Raw flash, UBI | Yes | Yes | No | No | No | FIS | NAND
Network boot | TFTP, NFS, HTTP | TFTP, NFS | TFTP, HTTP | No | TFTP, HTTP | TFTP | No
Verified boot | FIT, UEFI | FIT | UEFI, GPG | UEFI | UEFI | No | No
A/B selection | `bootcount`, scripts | *bootchooser* | Scripts | Attempt counter | Capsules | No | No
UEFI services | Yes | Partly | Uses them | Uses them | Reference | No | No
New design | Yes | Yes | x86 | x86, Arm UEFI | x86, servers | No | No

: Boot loaders compared {#tbl-bl-compare}

Situation | Choice
---|---
Arm or RISC-V board | U-Boot: the manufacturer already supports it
The same, robust updates are the first need, and the SoC is supported | Barebox
Industrial PC, UEFI firmware | systemd-boot with unified kernel images, or GRUB
x86 board without firmware, or full control wanted | coreboot + payload; U-Boot on supported boards
Shortest boot time | U-Boot SPL in falcon mode
Microcontroller | MCUboot
Several general-purpose distributions on an Arm board | U-Boot with its UEFI support, or EDK II

: Which boot loader? {#tbl-bl-choice}

::: tip
Do not change the boot loader of the manufacturer without a reason. The initialization of the DRAM is specific to the board, badly documented, and the most difficult part to write.
:::

::: exercises
1. Take two devices you own. With the serial port or the published sources, identify the boot loader and its version. How old is it?
2. Rewrite the scenario "once" of [lab 19](#lab-19) for Barebox, with its documentation on *bootchooser*. What disappears?
:::
