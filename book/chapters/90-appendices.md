```{=latex}
\appendix
```

# Command Cards {#app-cards}

## U-Boot {#sec-card-uboot}

Command | Purpose
---|---
`help`, `help cmd` | List the commands; explain one
`printenv`, `setenv name value`, `saveenv` | Environment: show, change, save
`env default -a` | Return to the built-in environment
`run name` | Execute the commands in a variable
`bdinfo` | Memory and addresses of the board
`md.b addr n`, `mw.l addr value` | Display, write memory
`mmc list`, `mmc dev 0`, `mmc part` | SD cards and eMMC
`ls mmc 0:1 /`, `load mmc 0:1 addr file` | Files on a partition
`mtd list`, `ubi part`, `ubifsmount` | Raw flash
`dhcp`, `ping`, `tftpboot addr file` | Network
`iminfo addr` | Check an image
`booti kernel initrd:size fdt` | Start an arm64 `Image`
`bootz kernel initrd:size fdt` | Start an arm32 `zImage`
`bootm addr#config` | Start a FIT image
`bootflow scan -lb` | Find and start a system automatically
`fdt addr a`, `fdt print /chosen` | Examine a device tree
`reset` | Restart

: U-Boot commands {#tbl-card-uboot}

## Buildroot {#sec-card-buildroot}

Command | Purpose
---|---
`make list-defconfigs` | Supported boards
`make O=../build name_defconfig` | Configure in a separate directory
`make menuconfig`, `linux-menuconfig`, `busybox-menuconfig`, `uclibc-menuconfig` | Configure
`make savedefconfig`, `linux-update-defconfig` | Save the configurations
`make` | Build what is missing
`make pkg-rebuild all`, `pkg-reconfigure`, `pkg-dirclean` | Build a package again
`make clean all` | Build everything again
`make source` | Download only
`make sdk` | Create a toolchain archive for application developers
`make legal-info` | License documents and sources
`make graph-size`, `graph-build`, `graph-depends` | Statistics
`make show-info`, `make pkg-stats` | Packages in JSON; state and vulnerabilities

: Buildroot commands {#tbl-card-buildroot}

## Kernel {#sec-card-kernel}

Command | Purpose
---|---
`make ARCH=arm64 defconfig`, `allnoconfig` | Starting points
`make menuconfig`, `olddefconfig` | Edit; accept defaults for new options
`scripts/config -e NAME -d NAME` | Change `.config` from a script
`make savedefconfig` | Reduced configuration
`make -j$(nproc) Image modules dtbs` | Compile
`make modules_install INSTALL_MOD_PATH=dir` | Install the modules
`make headers_install INSTALL_HDR_PATH=dir` | Headers for the C library
`make M=dir modules` | External module
`make CHECK_DTBS=y vendor/board.dtb` | Validate a device tree
`dtc -I dtb -O dts board.dtb` | Decompile a device tree
`dtc -I fs -O dts /proc/device-tree` | Tree of the running system
`fdtoverlay -i base.dtb -o out.dtb x.dtbo` | Apply an overlay
`scripts/diffconfig a b` | Compare two configurations

: Kernel build commands {#tbl-card-kernel}

# Kernel Parameters {#app-parameters}

Parameter | Effect
---|---
`console=ttyS0,115200` | Console; can be repeated: the last one is `/dev/console`
`earlycon` | Messages before the real console driver
`root=/dev/mmcblk0p2`, `root=PARTUUID=…` | Root file system
`rootfstype=squashfs`, `ro`, `rw` | Its type and mode
`rootwait` | Wait until the device appears
`ubi.mtd=rootfs root=ubi0:rootfs rootfstype=ubifs` | Root on UBIFS
`ubi.block=0,rootfs root=/dev/ubiblock0_0` | Read-only root on UBI
`root=/dev/nfs nfsroot=ip:/dir,vers=4.2,tcp` | Root on the network
`ip=dhcp`, `ip=client:server:gateway:mask:host:eth0:off` | Network address
`init=/bin/sh`, `rdinit=/bin/sh` | First program (disk, initramfs)
`quiet`, `loglevel=8`, `ignore_loglevel` | Quantity of messages
`initcall_debug` | Duration of each initialization function
`panic=5` | Restart 5 seconds after a panic
`mem=128M`, `maxcpus=1` | Limit the resources
`isolcpus=`, `nohz_full=`, `irqaffinity=` | Isolate cores for real time
`mtdparts=nand0:1M(boot),-(ubi)` | Flash partitions
`module.parameter=value` | Parameter of a built-in driver

: Common kernel parameters {#tbl-parameters}

The complete list is in `Documentation/admin-guide/kernel-parameters.txt`. Parameters unknown to the kernel are given to init: as arguments, or as environment variables if they contain `=`.

# From the Original Slides to This Book {#app-slides}

Slides | Subject | Here
---|---|---
2–8 | Definition, constraints, advantages, distributions, tools | [Chapter 1](#ch-introduction)
9–13 | Compilation tools, emulators, glibc, uClibc, dietlibc | Chapters [3](#ch-environment), [4](#ch-toolchains), [5](#ch-libc)
14, 85–92 | BusyBox | [Chapter 15](#ch-busybox), [lab 09](#lab-09)
15–32 | Graphical interfaces | [Chapter 30](#ch-graphics)
33–37, 62–64 | Boot sequence, boot loaders | Chapters [6](#ch-boot), [9](#ch-uboot)
38–54 | File systems | [Chapter 16](#ch-storage), [lab 13](#lab-13)
55–60 | NFS, DHCP, TFTP | [Chapter 18](#ch-network-boot), [lab 12](#lab-12)
65–74 | Kernel configuration, initramfs, parameters | [Chapter 12](#ch-kernel), [lab 08](#lab-08)
75–84 | Root file system, autotools | Chapters [4](#ch-toolchains), [14](#ch-rootfs)
93–104 | Buildroot | [Chapter 19](#ch-buildroot), [lab 11](#lab-11)
105–108 | BitBake | [Chapter 20](#ch-yocto)

: The course of 2010, version of May [@leclerc2010] {#tbl-slides-course}

Slides | Subject | Here
---|---|---
3–8 | Definition, constraints, advantages, commercial distributions | [Chapter 1](#ch-introduction)
9–11 | Compilation tools, emulators | Chapters [3](#ch-environment), [4](#ch-toolchains)
12–15 | glibc, uClibc, *EGLIBC*, dietlibc | [Chapter 5](#ch-libc)
16–20 | gcc, *Crosstool-NG*, *ELDK*, Buildroot, BitBake | Chapters [4](#ch-toolchains), [19](#ch-buildroot), [20](#ch-yocto)
21–38 | Graphical interfaces | [Chapter 30](#ch-graphics)
40–43 | Boot sequence | Chapters [6](#ch-boot), [11](#ch-boot-sequences)
44–46 | ramfs, tmpfs, *initrd*, initramfs | Chapters [6](#ch-boot), [16](#ch-storage)
47–60 | MTD, file systems, *XFS*, swap, choice | Chapters [16](#ch-storage), [17](#ch-filesystems), [lab 13](#lab-13)
61–67 | NFS, BOOTP, DHCP, TFTP | [Chapter 18](#ch-network-boot), [lab 12](#lab-12)
68–70 | Boot loaders, U-Boot | Chapters [7](#ch-bootloaders), [9](#ch-uboot), [10](#ch-uboot-env)
71–80 | Kernel: configuration, compilation, initramfs, parameters | Chapters [6](#ch-boot), [12](#ch-kernel), [lab 08](#lab-08)
81–90 | Root file system, dependencies, autotools, recipes | Chapters [4](#ch-toolchains), [14](#ch-rootfs)
91–99 | BusyBox | [Chapter 15](#ch-busybox), [lab 09](#lab-09)
100–110 | Buildroot | [Chapter 19](#ch-buildroot), [lab 11](#lab-11)
111–116 | *Books*, free documents | Bibliography, and the list below

: The course of 2010, version of October [@course2010oct]; its new subjects are in *italics* {#tbl-slides-october}

Slides | Subject | Here
---|---|---
3–6 | GNU/Linux, embedded Linux, licenses | Chapters [1](#ch-introduction), [34](#ch-licenses)
7–12 | Hardware, Arm, AllWinner A10, pcDuino | [Chapter 2](#ch-hardware)
13–20 | Boot, U-Boot, uImage, initramfs, kernel | Chapters [6](#ch-boot) to [12](#ch-kernel)
21–25 | Root file system, QEMU, qemu-debootstrap | Chapters [14](#ch-rootfs), [22](#ch-binary-distributions), [lab 16](#lab-16)
26–29 | Cross-compilation, man pages | Chapters [3](#ch-environment), [4](#ch-toolchains)
30–36 | Kernel and user modes, system calls | [Chapter 24](#ch-processes)
37–40 | Processes | [Chapter 24](#ch-processes), [lab 01](#lab-01)
41–43 | Threads | [Chapter 25](#ch-threads), [lab 02](#lab-02)
44–62 | Signals, pipes, System V IPC | [Chapter 26](#ch-ipc), labs [03](#lab-03) to [05](#lab-05)
63–64 | ioctl, I2C and SPI on the pcDuino | [Chapter 27](#ch-userspace-io), [lab 15](#lab-15)
65–67 | Kernel module | [Chapter 28](#ch-drivers), [lab 06](#lab-06)
68 | Links | Bibliography

: The workshop of 2013 [@workshop2013] {#tbl-slides-workshop}

## The reading list of the course {#sec-reading-2010}

The version of October 2010 ended with twenty books. Those that keep their value are in the bibliography, in a recent edition when there is one.

Subject | Book of the list | Today
---|---|---
Embedded Linux | Yaghmour; Hallinan; Ficheux | Good for the principles [@yaghmour2008; @hallinan2010; @ficheux]; for the practice, see [@simmonds2021] and [@bootlin]
The same | Lad (*Embedded Linux System Design and Development*); Hollabaugh (*Embedded Linux*); Abbott (*…Using Eclipse*) | Outdated tools
System programming | Blaess; Love; Matthew and Stones; Delacroix | [@blaess; @love2013]; the reference is [@kerrisk2010]
Threads, real time | Butenhof; Gallmeister; Nichols (*Pthreads Programming*) | [@butenhof1997; @gallmeister1995]: the interfaces have not changed
C, POSIX | Kernighan and Ritchie; Braquelaire; Lewine (*POSIX Programmer's Guide*) | [@kernighan1988]; the text of POSIX is free online
Network | Gay; Walton (two books on Linux sockets) | [@kerrisk2010]
Microcontrollers | Barr and Massa | [@barr2006]
Culture | *The Cathedral and the Bazaar* | [@raymond]; the slide attributed it to Walton by mistake
Free documents | *Advanced Linux Programming*; course of D. Revuz (in French) | [@alp2001]

: Books recommended in 2010 {#tbl-reading-2010}

# The Courses of Bootlin in This Book {#app-bootlin}

This appendix and the parts *Real Boards* and *Security in Depth* are adapted from the training materials of Bootlin, © 2004–2026 Bootlin, [Creative Commons BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/), sources at <https://github.com/bootlin/training-materials>. The changes are ours, and so are their errors.

## Where the slides went {#sec-bootlin-map}

Slides | Subject | Here
---|---|---
18–47 | Introduction, hardware, development environment | Chapters [1](#ch-introduction) to [3](#ch-environment)
48–85 | Toolchains, C libraries, crosstool-NG | Chapters [4](#ch-toolchains), [5](#ch-libc)
86–110 | ROM, BIOS, UEFI, ACPI, boot loaders | Chapters [6](#ch-boot) to [8](#ch-uefi), [36](#ch-boards)
111–125 | Exception levels, TF-A, OP-TEE, OpenSBI, chains of five SoCs | [Chapter 35](#ch-boot-chains)
126–166 | U-Boot, FIP, partition layouts | Chapters [9](#ch-uboot), [10](#ch-uboot-env), [35](#ch-boot-chains), [36](#ch-boards)
167–217 | Kernel: sources, configuration, compilation, command line | [Chapter 12](#ch-kernel)
218–245 | Root file system, NFS, initramfs | Chapters [14](#ch-rootfs), [18](#ch-network-boot), [36](#ch-boards)
246–256 | BusyBox | [Chapter 15](#ch-busybox)
257–294 | Access to hardware, `/dev`, `/sys`, modules | Chapters [27](#ch-userspace-io), [28](#ch-drivers), [37](#ch-board-hardware)
295–343 | Device tree, pin multiplexing | Chapters [13](#ch-device-tree), [37](#ch-board-hardware)
344–387 | Block and flash file systems | Chapters [16](#ch-storage), [17](#ch-filesystems)
388–415 | Libraries, Makefile, autotools, CMake, Meson, pkg-config | [Chapter 38](#ch-integration)
416–451 | Buildroot, Yocto, OpenWrt, distributions | Chapters [19](#ch-buildroot) to [22](#ch-binary-distributions), [38](#ch-integration)
452–471 | Licenses | [Chapter 34](#ch-licenses)
472–501 | systemd, graphics, multimedia, network, languages | Chapters [30](#ch-graphics), [38](#ch-integration)
502–542 | Application development and debugging | Chapters [31](#ch-debugging), [39](#ch-app-debugging)
543–552 | Resources | Bibliography

: *Embedded Linux system development* [@bootlin-embedded] {#tbl-bootlin-embedded}

Slides | Subject | Here
---|---|---
14–28 | Threat modeling | [Chapter 40](#ch-crypto)
29–63 | Cryptography, TLS, PKI | [Chapter 40](#ch-crypto)
64–92 | Privilege levels, MMU, TrustZone, TF-A, OP-TEE | Chapters [35](#ch-boot-chains), [41](#ch-barriers)
93–149 | Secure boot: ROM, UEFI, Raspberry Pi, AHAB, FIT, dm-verity | [Chapter 42](#ch-secure-boot)
150–166 | HSM, PKCS#11, keyring | [Chapter 43](#ch-keys)
167–240 | Permissions, capabilities, namespaces, cgroups, seccomp, SELinux, AppArmor, systemd | [Chapter 44](#ch-confinement)
241–258 | Measured boot, TPM, IMA, EVM | [Chapter 43](#ch-keys)
259–293 | Vulnerabilities, CRA, SBOM, versions | [Chapter 45](#ch-maintenance)
294–309 | A/B updates, SWUpdate, RAUC, hawkBit | [Chapter 45](#ch-maintenance)
313–317 | Smack | [Chapter 44](#ch-confinement)

: *Embedded Linux security* [@bootlin-security] {#tbl-bootlin-security}

Laboratory guide | Here
---|---
Toolchain; U-Boot and TF-A; kernel; NFS (four boards) | [Chapter 36](#ch-boards); in QEMU, labs [07](#lab-07) to [12](#lab-12)
Hardware access, device tree, nunchuk, block file systems | [Chapter 37](#ch-board-hardware)
Third-party libraries, Buildroot, systemd | [Chapter 38](#ch-integration), [lab 22](#lab-22)
Application development, remote debugging | [Chapter 39](#ch-app-debugging), [lab 22](#lab-22)
Security: PKI, benchmark, seccomp, systemd, RAUC, PKCS#11, FIT | Chapters [40](#ch-crypto) to [45](#ch-maintenance), [lab 21](#lab-21)
Security: AHAB, trusted application, SELinux, CVE analysis | Described in chapters [41](#ch-barriers) to [45](#ch-maintenance), not executed here

: The laboratory guides {#tbl-bootlin-labs}

The programs of labs 21 and 22 were written for this book; they do not contain code from the guides.

## What was corrected or updated {#sec-bootlin-corrections}

These courses are of excellent quality. A few points deserved a correction, or have changed:

Point | In the documents | Here
---|---|---
Exception levels | "ARMv7 and v8 have four levels" | EL0–EL3 belong to ARMv8; ARMv7 has PL0–PL2 and a monitor mode
TrustZone-M | ARMv7-M | ARMv8-M
`mprotect()` on 1024 bytes | Presented as a protection of these bytes | The whole page is concerned (demonstrated in lab 21)
NAND endurance | Up to 1,000,000 cycles for SLC | About 100,000
`flash_eraseall` | Used | Replaced by `flash_erase`
`-E nodiscard` | "Disables bad block discarding" | Skips the *discard* (TRIM) of the card
Meson | `meson --cross-file …` | `meson setup --cross-file …`
OpenSSL | 1.1.1; engine `pkcs11` | 3.x; `pkcs11-provider`; engines removed in 4.0
RSA encryption of a message | Direct, PKCS#1 v1.5 padding by default | Hybrid, with OAEP
Order of the operations | Encrypted, then signed | Signed, then encrypted: the signature concerns what the author wrote
Signature of the FIT | `required = "image"` | `required = "conf"`: otherwise parts can be mixed (attack executed in lab 21)
Certificates of the lab | No constraints or usages | Profiles with `basicConstraints` and `extendedKeyUsage`
S/MIME, OpenPGP | Both presented with the PKI | OpenPGP uses a web of trust
Renegotiation | Presented for TLS in general | Removed from TLS 1.3
Integrity by a hash | Presented alone | Only against accidents; an attacker requires a MAC or a signature
Ambient capabilities | Need `CAP_SETPCAP` | Do not need it: *permitted* and *inheritable* are sufficient
EPSS | *Exploitation Predictability…* | *Exploit Prediction Scoring System*
Name in CPE 2.3 | Example with a missing field | 11 fields after `cpe:2.3`
RAUC script for U-Boot | `for … in "${BOOT_ORDER}"` | Without quotes: with the modern parser of U-Boot, a single turn otherwise
BeaglePlay | U-Boot 2021.01 from TI and `k3-image-gen` | Mainline U-Boot, *binman*
Command line of the kernel | `CONFIG_CMDLINE` as an override | Default value only; `CMDLINE_FORCE` overrides
systemd and musl | Not supported | Experimental since version 259

: Corrections and updates {#tbl-bootlin-corrections}
