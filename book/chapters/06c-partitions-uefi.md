# MBR, GPT, and UEFI {#ch-uefi}

A PC does not start like an Arm board. Its firmware is already present, and an agreement between the firmware and the disk says where the next program is. This agreement had two versions: the [BIOS]{.idx} with the MBR (1983), and [UEFI]{.idx} with the GPT. The second also reaches Arm and RISC-V.

All dumps of this chapter come from [lab 20](#lab-20).

## The MBR {#sec-mbr}

The [MBR]{.idx key="MBR (master boot record)"} (*master boot record*) is the first sector of the disk, 512 bytes, with a program *and* a table.

Offset | Size | Content
---:|---:|---
0 | 440 | Program (16-bit code)
440 | 4 | Disk signature, used by `PARTUUID`
444 | 2 | Reserved
446 | 4 × 16 | Four partition entries
510 | 2 | Signature `55 aa`

: Structure of the MBR {#tbl-mbr}

### What the BIOS does {#sec-mbr-boot}

```{.seq caption="Start with a BIOS and an MBR" #fig-mbr-boot}
participants: BIOS, MBR code, Boot sector, Boot loader
BIOS: tests, looks for a bootable disk
BIOS -> MBR code: loads sector 0 at 0x7c00, jumps (DL = disk)
MBR code: moves itself to 0x0600
MBR code: finds the active partition (0x80)
MBR code -> Boot sector: loads its 1st sector at 0x7c00, jumps
Boot sector -> Boot loader: loads the following stages
Boot loader: menu, kernel, initramfs
```

1. The processor starts in 16-bit *real mode*: addresses of 20 bits, 1 MB of memory.
2. The BIOS reads the first sector of each disk, in the configured order, and accepts it if it ends with `55 aa`. It checks nothing else: no signature in the cryptographic sense.
3. The program has 440 bytes to find the rest. That is why every boot loader for BIOS is cut into stages. GRUB puts its second stage (`core.img`) in the unused sectors between the MBR and the first partition, a place that belongs to nobody.
4. These programs use the services of the BIOS by software interrupts: `INT 10h` for the screen, `INT 13h` for the disks.

The lab contains a complete MBR:

```{.asm include="20-x86-uefi/mbr.S"}
```

```
Booting from Hard Disk...
MBR: running at 0x0600
VBR: started from the active partition
```

### The partition table {#sec-mbr-table}

```
$ hexdump -C -s 446 -n 66 mbr.img
000001be  00 20 21 00 0c 61 21 00  00 08 00 00 00 10 00 00
000001ce  80 61 22 00 83 e3 23 00  00 18 00 00 00 20 00 00
…
000001fe  55 aa
```

Bytes of the second entry | Field | Value
---|---|---
`80` | Status | Active
`61 22 00` | First sector, CHS | Obsolete geometry
`83` | Type | Linux
`e3 23 00` | Last sector, CHS | Obsolete
`00 18 00 00` | First sector, LBA | 0x1800 = 6,144
`00 20 00 00` | Number of sectors | 0x2000 = 8,192: 4 MB

: Reading a partition entry {#tbl-mbr-entry}

Type | Meaning | Type | Meaning
---|---|---|---
`0c` | FAT32 (LBA) | `8e` | Linux LVM
`05`, `0f` | Extended | `da` | Data without file system
`82` | Linux swap | `ee` | Protective: the disk uses GPT
`83` | Linux | `ef` | EFI system partition on an MBR disk

: Common MBR types {#tbl-mbr-types}

**Modes.** There are four entries. To have more, one of them becomes an *extended* partition, which contains a chain of *logical* partitions, each preceded by its own table (EBR). They are numbered from 5 under Linux.

**Limits.** The positions have 32 bits: 2 TiB with sectors of 512 bytes. There is one copy, without a checksum: one damaged sector and the disk is lost.

Many Arm Boot ROMs read the MBR too: that of the Raspberry Pi looks for a FAT partition. Others ignore the table completely and read a fixed offset.

## The GPT {#sec-gpt}

The [GPT]{.idx key="GPT (GUID partition table)"} (*GUID partition table*) is part of the UEFI specification, but works without UEFI: U-Boot and Linux read it on any architecture.

![Layout of a GPT disk](figures/ch06-gpt.pdf){#fig-gpt width=100%}

**LBA 0, the protective MBR.** One partition of type `ee` covers the disk, so that an old tool does not believe it empty:

```
000001be  00 00 02 00 ee 3a 1d 05  01 00 00 00 27 48 01 00
```

**LBA 1, the header:**

```
00000200  45 46 49 20 50 41 52 54  00 00 01 00 5c 00 00 00  |EFI PART....\...|
00000210  9f 03 6a 17 00 00 00 00  01 00 00 00 00 00 00 00
00000220  27 48 01 00 00 00 00 00  00 08 00 00 00 00 00 00
00000230  06 48 01 00 00 00 00 00  83 0e 33 5b 93 7a 7b 4e
00000240  97 c6 3d 32 a7 1e 06 45  02 00 00 00 00 00 00 00
00000250  80 00 00 00 80 00 00 00  10 04 62 b7 00 00 00 00
```

Offset | Field | Value here
---:|---|---
0 | Signature | `EFI PART`
8 | Revision, header size | 1.0, 92 bytes
16 | CRC-32 of the header | 0x176a039f
24, 32 | LBA of this header, of its copy | 1; 0x14827 = 84,007, the last sector
40, 48 | First and last usable LBA | 2,048; 83,974
56 | GUID of the disk |
72 | LBA of the entries | 2
80, 84 | Number and size of entries | 128 of 128 bytes
88 | CRC-32 of the entries | 0xb7620410

: The GPT header {#tbl-gpt-header}

**LBA 2 to 33, the entries.** Each has a type GUID, a unique GUID, the first and last LBA, attributes, and a name of 36 UTF-16 characters:

```
00000400  28 73 2a c1 1f f8 d2 11  ba 4b 00 a0 c9 3e c9 3b   type: C12A7328-… (ESP)
00000410  b6 fa ae 30 bf 8c c9 49  b7 dc 03 2e d8 80 69 ff   unique GUID
00000420  00 08 00 00 00 00 00 00  ff 47 01 00 00 00 00 00   LBA 2048 to 83967
00000430  00 00 00 00 00 00 00 00  45 00 53 00 50 00 00 00   attributes, "ESP"
```

The first three fields of a GUID are little-endian: `28 73 2a c1` is written `C12A7328`.

Type GUID | Partition
---|---
`C12A7328-F81F-11D2-BA4B-00A0C93EC93B` | EFI system partition (ESP)
`0FC63DAF-8483-4772-8E79-3D69D8477DE4` | Linux data
`B921B045-1DF0-41C3-AF44-4C6F280D3FAE` | Linux root, arm64
`4F68BCE3-E8CD-4DB1-96E7-FBCAF984B709` | Linux root, x86-64
`3DE21764-95BD-54BD-A5C3-4ABE786F38A8` | U-Boot environment
`21686148-6449-6E6F-744E-656564454649` | BIOS boot: second stage of GRUB on GPT

: Useful GPT types {#tbl-gpt-types}

Aspect | MBR | GPT
---|---|---
Partitions | 4 primary, more by a chain | 128 usually
Maximum size (512-byte sectors) | 2 TiB | 8 ZiB
Copies, checksum | 1, none | 2, CRC-32
Identification | 1-byte type | Type GUID, unique GUID, name
Space used | 1 sector | 34 sectors at the start, 33 at the end
Boot program | Contained in the sector | None: a file in the ESP

: MBR and GPT {#tbl-mbr-gpt}

### Consequences for embedded systems {#sec-gpt-embedded}

- **The end of the disk.** Writing a 2 GB image to an 8 GB card leaves the copy of the table in the middle. Linux reports it; `sgdisk -e /dev/mmcblk0` moves it to the end.
- **Conflict with the boot loader.** Some Boot ROMs read U-Boot at 8 KB or 1 KB, where the GPT entries are. The solutions: use the MBR, a second possible location of the ROM (Allwinner: 128 KB), fewer entries, or an eMMC boot partition.
- **Alignment.** Start each partition at a multiple of 1 MiB (LBA 2,048). An erase block shared by two partitions means slow writes and more risk. The first version of our disks started at sector 34, the default of `genimage`; the option `align = 1M` corrects this.
- **Names.** `root=PARTLABEL=rootfs` and `PARTUUID=` do not depend on the order of discovery of the disks.
- **Hybrid tables** (an MBR describing GPT partitions as well) exist for difficult cases; avoid them.

```
# sgdisk -n 1:2048:+64M -t 1:ef00 -c 1:ESP  -n 2:0:+512M -c 2:rootfs-a  /dev/mmcblk0
# sgdisk -v /dev/mmcblk0                       # verify
# sgdisk -b table.bin /dev/mmcblk0             # save
```

## UEFI {#sec-uefi}

[UEFI]{.idx} (*Unified Extensible Firmware Interface*) is a specification [@uefispec], not a program. It defines how an operating system finds and uses the firmware. EDK II, the products of AMI, Insyde, and Phoenix, and U-Boot implement it.

### The phases {#sec-uefi-phases}

![From power-on to Linux with UEFI](figures/ch06-uefi.pdf){#fig-uefi width=100%}

- **SEC**: first instructions; uses the cache as RAM; root of trust.
- **PEI**: initializes the memory. On Intel, this work is done by the [FSP]{.idx key="FSP (Intel Firmware Support Package)"} (*Firmware Support Package*), a binary supplied by Intel.
- **DXE**: loads drivers for PCI, disks, network, and display.
- **BDS**: the *boot manager* reads the variables and chooses an entry.
- **TSL**: the EFI program chosen runs, for example GRUB or Linux itself.
- **RT**: after `ExitBootServices()`, only the *runtime services* remain.

### EFI programs {#sec-efi-programs}

An EFI program is a [PE/COFF]{.idx} file, the format of Windows executables, started in 64-bit mode with a system table as argument. The Linux kernel compiled with `CONFIG_EFI_STUB` *is* one: a small part, the [EFI stub]{.idx}, plays the role of the boot loader. The same file can still be started the old way:

```
$ file bzImage.efi
Linux kernel x86 boot executable, bzImage, version 7.3.11-uefi … 64-bit EFI handoff entry point
```

The program finds its environment in two groups of services:

Boot services (before the kernel) | Runtime services (always)
---|---
`AllocatePages()`, `GetMemoryMap()` | `GetVariable()`, `SetVariable()`
`LoadImage()`, `StartImage()` | `GetTime()`, `SetTime()`
`LocateProtocol()`: disk, file, network, display | `ResetSystem()`
`ExitBootServices()` | `UpdateCapsule()`: firmware update

: UEFI services {#tbl-uefi-services}

### The EFI system partition {#sec-esp}

The [ESP]{.idx key="ESP (EFI system partition)"} is a FAT partition that the firmware can read. The files are the interface: no more hidden sectors.

```
/EFI/BOOT/BOOTX64.EFI       default program, used on removable media
/EFI/debian/grubx64.efi     program installed by a distribution
/EFI/Linux/product-1.5.efi  unified kernel image (UKI)
```

The default name depends on the architecture: `BOOTX64.EFI`, `BOOTIA32.EFI`, `BOOTAA64.EFI`, `BOOTRISCV64.EFI`. An embedded product can put its only kernel there: the lab does it, with the command line and the initramfs *inside* the kernel. A [unified kernel image]{.idx} groups the same elements with `ukify`, and can be signed as a whole.

### The variables and the boot manager {#sec-efi-variables}

The firmware keeps variables in its flash. `BootOrder` is a list of numbers; each `Boot####` contains a name, a device path, and options.

```
# efibootmgr -v
BootCurrent: 0001
BootOrder: 0001,0000
Boot0001* Product  HD(1,GPT,…)/File(\EFI\BOOT\BOOTX64.EFI)
# efibootmgr -c -d /dev/sda -p 1 -L "Product B" -l '\EFI\Linux\b.efi'
# efibootmgr -n 0002              # BootNext: next start only
```

`BootNext` is a *one-time* choice, erased by the firmware: exactly what an A/B update needs, and the equivalent of the variable `once` of [lab 19](#lab-19). Linux shows the variables in `/sys/firmware/efi/efivars`. The files are immutable by default (`chattr -i`), because deleting some of them has made machines unusable.

### Secure Boot {#sec-uefi-secure-boot}

Variable | Content
---|---
PK | *Platform key*: owner of the machine
KEK | Keys allowed to modify the lists
db, dbx | Authorized; forbidden certificates and hashes

: Secure Boot keys {#tbl-secureboot}

The firmware starts only programs signed by a key of `db`. On commercial machines this list contains the certificates of Microsoft; the program *shim*, signed by Microsoft, then introduces the key of the distribution. For your own product, install your own PK, KEK, and db, and sign one UKI: neither shim nor GRUB is necessary.

```
$ sbsign --key db.key --cert db.crt --output product.efi product-unsigned.efi
```

### ACPI and the device tree {#sec-acpi}

UEFI starts a program; it does not describe the hardware. On x86 this is the role of [ACPI]{.idx}: tables, and methods in bytecode (AML) that the kernel interprets. On Arm, servers use ACPI, and embedded boards pass a device tree through a UEFI configuration table. The EBBR specification [@ebbr] defines this subset of UEFI for embedded boards, implemented by U-Boot.

Aspect | BIOS | UEFI | U-Boot, classic way
---|---|---|---
Mode at the start | 16 bits | 64 bits (or 32) | 32 or 64 bits
Next stage | Sector 0 | File in a FAT partition | Script, `extlinux.conf`
Table | MBR | GPT (MBR possible) | Both, or fixed offsets
Hardware description | ACPI | ACPI, or device tree | Device tree
Settings | CMOS | Authenticated variables | Environment
Verification | None | Secure Boot | Signed FIT
Update of the firmware | Vendor tool | Capsules, `fwupd` | Your script

: Three ways to start {#tbl-boot-ways}

## U-Boot and UEFI on an Intel board {#sec-uboot-uefi}

U-Boot can be placed on either side of the UEFI interface, or on both [@ubootx86].

![U-Boot on an x86 machine: four positions](figures/ch06-uboot-x86.pdf){#fig-uboot-x86 width=100%}

### 1. U-Boot is the firmware ("bare mode") {#sec-uboot-bare}

U-Boot replaces the BIOS in the SPI flash. The processor executes its first instruction at the *reset vector*, 16 bytes below 4 GB, where the flash is visible. The file `u-boot.rom` has the size of the flash and contains more than U-Boot:

Component | Role
---|---
Flash descriptor, [Intel ME]{.idx} | Regions of the flash; firmware of the management engine. Without it, the machine does not start, or stops after 30 minutes
Microcode | Corrections of the processor
FSP (or MRC on older chips) | Initialization of the DRAM and the chipset
VBT, video ROM | Display configuration
U-Boot + device tree | The code; on x86 the device tree configures *U-Boot* itself

: Content of a U-Boot ROM for Intel {#tbl-uboot-rom}

```{.seq caption="U-Boot as the firmware of an Intel board" #fig-uboot-intel}
participants: Reset vector, U-Boot start, FSP, U-Boot, Linux
Reset vector -> U-Boot start: 16-bit code at 0xfffffff0
U-Boot start: 32-bit mode, microcode, cache as RAM
U-Boot start -> FSP: initialize the memory
FSP --> U-Boot start: DRAM ready, list of areas (HOB)
U-Boot start -> U-Boot: relocation to DRAM
U-Boot: PCI, SATA, USB, writes the ACPI tables
U-Boot -> Linux: zboot, or bootefi
```

The binaries come from Intel or from the original firmware, with their own licenses: U-Boot does not contain them. The supported boards are few: Minnowboard MAX, some Bay Trail, Cherry Hill, and Apollo Lake boards, some Chromebooks, Edison, Galileo, and QEMU. See `doc/arch/x86/` and `doc/board/intel/`.

::: warning
Before writing a ROM, save the original with an external programmer (`flashrom`), and verify that you can restore it. An error cannot be repaired from the board itself.
:::

### 2. U-Boot *provides* UEFI {#sec-uboot-efi-loader}

With `CONFIG_EFI_LOADER`, enabled by default, U-Boot offers boot and runtime services to EFI programs, on x86, Arm, and RISC-V. Debian, Fedora, or openSUSE then start on a small board as on a server.

```
=> bootefi hello                               # built-in test
=> load virtio 0:1 0x4000000 EFI/BOOT/BOOTX64.EFI
=> bootefi 0x4000000                           # start a program
=> efidebug boot add -b 1 product virtio 0:1 EFI/Linux/a.efi
=> efidebug boot order 1; bootefi bootmgr      # the UEFI boot manager
=> printenv -e                                 # UEFI variables
```

In the lab, U-Boot is the firmware of the PC, and Linux believes it is on an ordinary UEFI machine:

```
U-Boot 2026.10-fw …
  1  0x00000800  0x000147ff  "ESP"
     type:  c12a7328-f81f-11d2-ba4b-00a0c93ec93b (EFI System Partition)
Booting /EFI\BOOT\BOOTX64.EFI
…
efi: EFI v2.11 by Das U-Boot
BOOT: UEFI, 64-bit firmware
VARIABLES: 10
```

Differences from a complete UEFI firmware: the variables are kept in a file `ubootefi.var` of the ESP by default, so anybody who can write to this partition changes them (for a product: secure storage through OP-TEE); changing them from Linux is limited; and there is no graphical setup menu.

### 3. U-Boot is *started by* UEFI {#sec-uboot-payload}

The board has a UEFI firmware that you cannot or do not want to replace, which is the usual case on Intel, but you want U-Boot: the same scripts and updates as your Arm products. U-Boot is then compiled as an EFI program and placed in the ESP. Two forms:

- **Payload** (`efi-x86_payload64_defconfig` → `u-boot-payload.efi`): a small EFI program calls `ExitBootServices()`, then starts a complete U-Boot which controls the hardware *with its own drivers*.
- **Application** (`efi-x86_app64_defconfig` → `u-boot-app.efi`): U-Boot remains a UEFI program and uses the drivers of the firmware. It works on more machines; it is intended for tests and development.

```
BdsDxe: starting Boot0001 … 
U-Boot EFI Payload
U-Boot 2026.10-payload …
Model: EFI x86 Payload
=> scsi scan; load scsi 0:1 0x4000000 bzImage; zboot 0x4000000
Valid Boot Flag
Building boot_params at 90000
Starting kernel ...
```

`zboot` uses the historical [x86 boot protocol]{.idx}: a header in `bzImage`, and a `boot_params` structure, the *zero page*, which contains the memory map and the command line. This is the counterpart of `booti` on Arm.

In our first test the payload did not find the virtio disk; its default configuration has a driver for SATA (AHCI), which the script now uses. This is the general limit of this form: **the devices that U-Boot needs must have a driver in U-Boot**.

### 4. U-Boot as payload of coreboot or Slim Bootloader {#sec-uboot-coreboot}

coreboot, or [Slim Bootloader]{.idx}, the open boot loader published by Intel, initializes the board and gives control to U-Boot (`coreboot_defconfig`, `coreboot64_defconfig`, `slimbootloader_defconfig`). It is the most reasonable architecture for a new Intel board: Intel maintains the initialization, U-Boot the rest.

### Which one? {#sec-uboot-x86-choice}

Position | Advantages | Disadvantages
---|---|---
Firmware | Complete control, fast start | Few boards, binaries of Intel, need of a programmer
Provides UEFI | Standard distributions | Partial implementation
Payload | Keeps the vendor's firmware; common scripts with Arm | Two loaders, drivers to add, longer start
With coreboot or Slim Bootloader | Clear separation, maintained | A more complex build

: Positions of U-Boot on Intel {#tbl-uboot-x86}

For an ordinary industrial PC, ask first whether U-Boot is needed: UEFI → signed UKI, with `BootNext` for updates, has fewer parts.

::: exercises
1. Do [lab 20](#lab-20). In the MBR, make the first partition active. What is displayed? And if no partition is active?
2. With `dd`, erase the first 34 sectors of a copy of `direct.img`, then repair it with `gdisk` from the copy at the end.
3. Sign `bzImage.efi` with your own keys and enable Secure Boot in OVMF. Then start the unsigned version.
:::
