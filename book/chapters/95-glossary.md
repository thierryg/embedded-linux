# Glossary {- #glossary}

```{=latex}
\markboth{Glossary}{Glossary}
```

Terms in *italics* have their own entry or are the expansion of an abbreviation.

A/B update
:   Update written to an inactive copy of the system, which becomes active at the next boot.

ABI
:   *Application binary interface*: how compiled code passes arguments, calls the system, and lays out data.

AEAD
:   *Authenticated encryption with associated data*: encryption that also detects any change, such as AES-GCM.

AHAB
:   *Advanced High Assurance Boot*: secure boot of the i.MX8 and i.MX9 processors.

Applet
:   One of the commands contained in the BusyBox program.

Barebox
:   Boot loader derived from *U-Boot*, with an interface similar to Linux.

BitBake
:   Task engine used by OpenEmbedded and *Yocto*.

Block device
:   Storage accessed in blocks at any position: eMMC, SD, disk.

Boot loader
:   Program that initializes the board, then loads and starts the kernel.

Boot ROM
:   First program executed by a *SoC*; written in the chip, not modifiable.

Bootcount
:   Counter of start attempts kept by *U-Boot*, used to return to the old system after a failed update.

BSP
:   *Board support package*: boot loader, kernel, device tree, and configuration for a board.

Buildroot
:   Tool that builds a complete system from sources with makefiles and *Kconfig*.

BusyBox
:   Single program that provides small versions of several hundred Unix commands.

Canadian cross
:   Build of a compiler on machine A, which runs on B and produces code for C.

Capability
:   One of the 41 privileges into which Linux divides the power of root.

Cgroup
:   *Control group*: set of processes whose resources are counted and limited together.

Character device
:   Device accessed as a stream of bytes, such as a serial port.

CMA
:   *Contiguous memory allocator*: reserves large areas of physical memory for devices.

CPIO
:   Archive format of the *initramfs*.

Cross-compilation
:   Compilation on one architecture for another.

CVE
:   Public identifier of a vulnerability.

Defconfig
:   Reduced configuration containing only the values that differ from the defaults.

DESTDIR
:   Directory added in front of the installation paths, at the time of the copy only.

Device tree
:   Description of the hardware, as data, given to the kernel by the boot loader.

devtmpfs
:   File system in which the kernel creates the device files.

DHCP
:   Protocol that gives a machine its network address.

dm-verity
:   Kernel mechanism that checks each block of a read-only file system.

DMA
:   *Direct memory access*: transfer between a device and memory without the processor.

DRM/KMS
:   Kernel interface for displays and graphics processors.

DTB, DTBO
:   Compiled device tree, compiled overlay. More terms in the [lexicon of the device tree](#sec-dt-lexicon).

DTS, DTSI, DTSO
:   Sources of a device tree: board, included file, overlay.

ECC
:   *Error-correcting code*, indispensable on NAND flash.

EFI stub
:   Part of the Linux kernel that makes it an EFI program, able to start without a boot loader.

ELF
:   Format of programs, objects, and libraries.

eMMC
:   Flash memory with its controller in one chip; seen as a *block device*.

Environment
:   Variables of *U-Boot*, saved in flash, that decide what is started.

Erase block
:   Smallest area of a flash memory that can be erased.

ESP
:   *EFI system partition*: FAT partition where UEFI finds its programs.

Exception level
:   Privilege level of an ARMv8 processor, from EL0 (applications) to EL3 (secure monitor).

Falcon mode
:   Boot in which the *SPL* starts Linux without the complete *U-Boot*.

FIP
:   *Firmware Image Package*: file that contains the stages loaded by *TF-A*.

FIT
:   *Flattened image tree*: file grouping kernel, device tree, and initramfs, with hashes and signatures.

Framebuffer
:   Memory area that represents the screen.

FSP
:   *Firmware Support Package*: binary supplied by Intel that initializes memory and chipset.

FTL
:   *Flash translation layer*: makes a flash memory look like a disk.

GPIO
:   Pin that the software reads or drives.

GPT
:   *GUID partition table*: partition table with names, unique identifiers, checksums, and a second copy.

Host
:   Machine on which one works; also, for autotools, the machine on which the program will run.

HSM
:   *Hardware security module*: device that creates and uses keys without ever giving them.

I2C
:   Two-wire bus with addresses.

IIO
:   *Industrial I/O*: kernel subsystem for converters and sensors.

IMA
:   *Integrity Measurement Architecture*: measurement and verification of files by the kernel.

Init
:   First process, PID 1.

Initramfs
:   Archive extracted by the kernel in memory and used as the first root file system.

Initrd
:   Older mechanism: image of a file system in a RAM disk.

JFFS2
:   Log-structured file system for small raw flash memories.

JTAG
:   Hardware interface to control a processor and program its memories.

Kconfig
:   Configuration language of the kernel, also used by BusyBox, U-Boot, and Buildroot.

Latency
:   Time between an event and the reaction to it.

Layer
:   In *Yocto*, a set of recipes with a common purpose.

LSM
:   *Linux Security Module*: interface used by SELinux, AppArmor, Smack, and Landlock.

LTS
:   *Long-term support*: version maintained for several years.

MBR
:   *Master boot record*: first sector of a disk, with a program of 440 bytes and four partition entries.

mdev
:   Small device manager contained in BusyBox.

MMU
:   *Memory management unit*: translates virtual addresses and protects processes.

MODALIAS
:   String with which the kernel describes a device, used to find its module.

Module
:   Kernel code that can be loaded and removed while the system runs.

MTD
:   *Memory technology device*: kernel subsystem for raw flash.

musl
:   Small, modern C library under the MIT license.

Namespace
:   Private view of a global resource (mounts, processes, network) given to a group of processes.

NAND, NOR
:   Two types of flash memory.

OP-TEE
:   Small secure system that runs beside Linux in TrustZone.

OpenSBI
:   Firmware that runs in the most privileged mode of RISC-V processors.

Overlay
:   (1) File system that superimposes a writable layer on a read-only one. (2) Fragment added to a *device tree*.

PCR
:   Register of a *TPM* that can only be extended, never written.

Pinmux
:   Selection of the function of each pin of a *SoC*.

PKCS#11
:   Standard C interface to the objects of an *HSM*, a token, or OP-TEE.

PMIC
:   Power management integrated circuit.

PREEMPT_RT
:   Kernel option that makes nearly all the kernel preemptible.

PSCI
:   *Power State Coordination Interface*: calls by which the kernel asks the firmware to start or stop cores.

PTXdist
:   Build system by Pengutronix, with separate configurations for user space and hardware.

QEMU
:   Emulator of processors and complete machines.

Recipe
:   In *Yocto*, the description of how to build a component.

Root file system
:   File system mounted on `/`.

RTOS
:   Real-time operating system.

SBOM
:   *Software bill of materials*: list of the components of a product.

seccomp
:   Kernel mechanism that restricts the system calls of a process.

Secure boot
:   Boot in which each stage checks the signature of the next.

Secure Boot
:   UEFI function that starts only signed programs.

SoC
:   *System on chip*: processor, controllers, and peripherals in one circuit.

SONAME
:   Name written in a shared library, by which programs look for it at execution.

SPI
:   Serial bus with a clock and one selection line for each device.

SPL
:   Small first part of *U-Boot*, which initializes the DRAM.

SquashFS
:   Compressed, read-only file system.

Staging
:   In *Buildroot*, directory with headers and libraries used to compile for the target.

Sysroot
:   Copy of the target's headers and libraries used by the cross compiler.

Target
:   The embedded device.

TF-A
:   *Trusted Firmware-A*: reference firmware for the secure mode of Arm processors.

TFTP
:   Very simple file transfer protocol, used by boot loaders.

Toolchain
:   Compiler, binutils, C library, and headers for a target.

TPM
:   *Trusted Platform Module*: standardized component that keeps keys and measurements.

Triplet
:   Name of a target, such as `aarch64-linux-gnu`.

TrustZone
:   Division of an Arm processor into a normal world and a secure world.

U-Boot
:   The most widely used boot loader on embedded boards.

UBI
:   Layer that manages volumes, wear, and bad blocks on raw flash.

UBIFS
:   File system for *UBI* volumes.

uClibc-ng
:   Configurable C library for small systems.

UEFI
:   *Unified Extensible Firmware Interface*: specification of the interface between firmware and operating system.

UKI
:   *Unified kernel image*: kernel, command line, and initramfs in one signed EFI program.

VEX
:   *Vulnerability Exploitability eXchange*: statement that says whether a product is affected by a vulnerability.

Watchdog
:   Counter that restarts the board if the software does not reload it.

Wear leveling
:   Distribution of the erase operations over all the blocks of a flash memory.

XIP
:   *Execute in place*: execution of code directly from flash.

Yocto Project
:   Project that develops tools for building distributions around BitBake and OpenEmbedded.
