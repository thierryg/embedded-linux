# A Catalog of Embedded File Systems {#ch-filesystems}

[Chapter 16](#ch-storage) explained the principles and gave a short answer. This one is the reference: each file system with its qualities, its faults, its license, its tools, and measurements.

## Overview {#sec-fs-overview}

![Which file system on which storage](figures/ch12-fsmap.pdf){#fig-fsmap width=100%}

The kernel part of all the file systems below, except when noted, is in the Linux sources, directory `fs/`, under GPL-2.0: `https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git`. The table gives the *tools* that create and repair them.

File system | Tools: repository | License of the tools
---|---|---
SquashFS | `https://github.com/plougher/squashfs-tools` | GPL-2.0+
EROFS | `https://git.kernel.org/pub/scm/linux/kernel/git/xiang/erofs-utils.git` | GPL-2.0+; library also Apache-2.0
cramfs | `https://github.com/npitre/cramfs-tools` | GPL-2.0+
romfs | `https://github.com/chexum/genromfs` | GPL-2.0+
JFFS2, UBI, UBIFS | `git://git.infradead.org/mtd-utils.git` | GPL-2.0
ext2, ext3, ext4 | `https://git.kernel.org/pub/scm/fs/ext2/e2fsprogs.git` | GPL-2.0
F2FS | `https://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git` | GPL-2.0
Btrfs | `https://github.com/kdave/btrfs-progs` | GPL-2.0
XFS | `https://git.kernel.org/pub/scm/fs/xfs/xfsprogs-dev.git` | GPL-2.0
FAT | `https://github.com/dosfstools/dosfstools` | GPL-3.0+
exFAT | `https://github.com/exfatprogs/exfatprogs` | GPL-2.0+
composefs | `https://github.com/composefs/composefs` | GPL-2.0+, LGPL-2.1+, Apache-2.0
YAFFS2 (outside Linux) | `https://github.com/Aleph-One-Ltd/yaffs2` | GPL-2.0 or commercial
littlefs (outside Linux) | `https://github.com/littlefs-project/littlefs` | BSD-3-Clause

: Tools, repositories, and licenses {#tbl-fs-repos}

## Read-only file systems {#sec-fs-ro}

### SquashFS

**For:** the best known, very compact, mature; every build system produces it. **Against:** reading one byte decompresses a complete block (128 KB by default); to change one file, make the image again. **Use:** system partition of most products, OpenWrt, live systems, snap packages.

```
$ mksquashfs rootfs/ rootfs.sqfs -all-root -comp zstd -b 256K
$ unsquashfs -ll rootfs.sqfs | head
```

### EROFS

**For:** compresses into blocks of *fixed output size* (4 KB), so that a random read loads little data; decompresses in place, with less memory; can share identical data between images. **Against:** larger than SquashFS with its default settings; needs a recent kernel for LZMA, DEFLATE, and Zstandard. **Use:** system partitions of Android, containers.

```
$ mkfs.erofs -zlz4hc,12 -C65536 --all-root rootfs.erofs rootfs/
```

### cramfs and romfs

[cramfs]{.idx}: simple, small code; files of 16 MB at most, 256 MB in total. Its only modern use is execution in place (XIP) from NOR. [romfs]{.idx}: no compression, a few kilobytes of code; for systems without MMU.

### Layers above a read-only image

- [dm-verity]{.idx}: a tree of hashes verifies each block read. With a signed root hash, the whole system is authenticated: this is how Android does it.
- [fs-verity]{.idx}: the same for one file, on ext4, F2FS, and Btrfs.
- [composefs]{.idx}: an EROFS image for the names, ordinary files for the contents; used with OSTree.

## Raw flash {#sec-fs-raw}

### JFFS2

**For:** simple, compressed, works directly on MTD, resists power cuts. **Against:** the mount scans the partition; RAM proportional to the size; slow when nearly full. **Use:** NOR of a few megabytes; existing products.

### UBIFS

**For:** fast mount, write-back cache, compression by file, wear leveling over the entire chip by UBI. **Against:** needs UBI, whose reserve is significant on small chips; not for eMMC. **Use:** the choice on raw NAND.

```
$ mkfs.ubifs -r rootfs -m 2048 -e 126976 -c 4000 -x zstd -o rootfs.ubifs
```

### YAFFS2

[YAFFS2]{.idx} was used by the first Android versions. **For:** designed for NAND, portable to other systems. **Against:** no compression, outside the official kernel: you maintain the patch. **Use:** none in a new Linux design.

## Block devices {#sec-fs-block}

Remember that an eMMC, an SD card, a USB stick, or an SSD contains a controller that manages the raw flash. The file system does not see it.

### ext4

**For:** robust, known by everybody, excellent `e2fsck`; can be extended while mounted; encryption and `verity`. **Against:** no checksum of the *data*, no compression. **Use:** default for a writable partition.

```
$ mkfs.ext4 -L data -m 1 -E lazy_itable_init=0,lazy_journal_init=0 /dev/mmcblk0p7
```

Without the last two options, the kernel finishes the initialization in the background during the first hours: unexpected writes in the factory tests. [ext2]{.idx} has no journal: only for small partitions rarely written.

### F2FS

**For:** writes grouped in large sequential segments, adapted to the controllers of flash; compression; often faster than ext4 for small random writes. **Against:** repair tool less proven; uses more space; sensitive to a nearly full volume. **Use:** data partition of Android phones.

### Btrfs

**For:** checksums of data, snapshots, compression, online resizing, `send` and `receive`: attractive for updates. **Against:** complex, heavier in RAM and CPU, difficult when full; copy-on-write increases the writes of databases. **Use:** gateways and equipment with a large storage.

### XFS

[XFS]{.idx} was created by Silicon Graphics in 1993, published under the GPL in 2000, and included in Linux 2.4. Its addresses have 64 bits: up to 8 EB for a volume, and 16 TB on a 32-bit processor.

**For:** very large files; parallel writes in several *allocation groups*; extents of variable size; fast recovery after a power cut; the journal can be on another disk (`mkfs.xfs -l logdev=`). **Against:** intended for large volumes: current versions of `mkfs.xfs` refuse less than 300 MB; needs more memory. **Use:** video recorders, storage servers.

### FAT and exFAT

**For:** read by everything: PCs, Boot ROMs, UEFI. **Against:** no rights, no links, no journal: a power cut during a write can damage it. FAT32 limits files to 4 GB. **Use:** boot and exchange partitions. Mount them read-only when possible.

### Others

[NILFS2]{.idx} keeps continuous snapshots; `ntfs3` reads Windows disks; `iso9660` and UDF are for optical disks. **Bcachefs** was removed from the kernel and is developed outside of it; **ReiserFS** has also been removed.

## In memory and special {#sec-fs-virtual}

File system | Role
---|---
`tmpfs` | Files in RAM, limited size: `/run`, `/tmp`
`ramfs`, `rootfs` | Without a limit; the initramfs
`overlayfs` | Union of a read-only and a writable layer
`proc`, `sysfs`, `debugfs`, `tracefs`, `configfs` | Interfaces of the kernel
`devtmpfs` | Device files
`efivarfs`, `pstore` | UEFI variables; messages of the last crash
NFS, 9p, virtiofs | Files of another machine: development, virtual machines
FUSE | File systems in user space

: File systems without storage {#tbl-fs-virtual}

`pstore` deserves to be known: with `ramoops`, the messages of a kernel panic remain in a reserved area of the RAM, and are readable after the restart in `/sys/fs/pstore`.

## Microcontrollers {#sec-fs-mcu}

[littlefs]{.idx} is designed for a microcontroller with some kilobytes of RAM and a SPI NOR flash; it resists power cuts. Linux does not have it in its sources, but a FUSE version exists. It is useful when a Linux processor and a microcontroller share a flash.

## Measurements {#sec-fs-measures}

The same tree everywhere: the Debian system of [lab 16](#lab-16), 5,070 entries, 234.2 MB of data.

File system | Options | Image (MB) | Ratio
---|---|---:|---:
SquashFS | xz | 91.8 | 39 %
SquashFS | zstd (level 15, default) | 96.2 | 41 %
EROFS | lzma, 64 KB | 97.7 | 42 %
SquashFS | gzip (default) | 101.0 | 43 %
EROFS | zstd 15, 64 KB | 102.8 | 44 %
SquashFS | lzo | 108.3 | 46 %
EROFS | deflate 9, 64 KB | 108.7 | 46 %
SquashFS | lz4 -Xhc | 113.2 | 48 %
EROFS | lz4hc 12, 64 KB | 119.7 | 51 %
JFFS2 | default, blocks of 128 KB | 121.1 | 52 %
UBIFS | zstd | 125.3 | 54 %
UBIFS | lzo (default) | 135.4 | 58 %
EROFS | none | 234.8 | 100 %
ext4 | blocks of 1 KB | 246.6 used | 105 %

: Size of the same system (1 MB = 1,000,000 bytes) {#tbl-fs-sizes}

What to remember:

- The *algorithm* counts more than the file system. SquashFS with xz is the smallest.
- The difference between xz and zstd is only 5 %, while zstd decompresses much faster on usual processors: it is the reasonable default today.
- The writable file systems compress less, because they work on blocks of 4 KB.

We did not measure speeds: on an emulated or a fast PC, they would say nothing about your board. Measure there, with a cold cache:

```
# echo 3 > /proc/sys/vm/drop_caches; time tar cf - /mnt | cat > /dev/null
# fio --name=r --filename=/mnt/big --rw=randread --bs=4k --size=64M --runtime=20
```

## Comparison {#sec-fs-compare}

Criterion | SquashFS | EROFS | JFFS2 | UBIFS | ext4 | F2FS | Btrfs | FAT
---|---|---|---|---|---|---|---|---
Storage | Block | Block | MTD | UBI | Block | Block | Block | Block
Writable | No | No | Yes | Yes | Yes | Yes | Yes | Yes
Compression | Yes | Yes | Yes | Yes | No | Option | Option | No
Survives a power cut | Not concerned | Not concerned | Yes | Yes | Yes | Yes | Yes | No
Checksum of data | No | No | Yes | Yes | No | No | Yes | No
Unix rights | Yes | Yes | Yes | Yes | Yes | Yes | Yes | No
Readable by U-Boot | Yes | Yes | Yes | Yes | Yes | No | Yes | Yes

: File systems compared {#tbl-fs-compare}

Product | System | Data
---|---|---
Router, 16 MB SPI NOR | SquashFS xz | JFFS2, overlay
Industrial board, 256 MB NAND | SquashFS on `ubiblock` | UBIFS
Gateway, 8 GB eMMC | SquashFS or EROFS + dm-verity, twice | ext4
Tablet, camera | EROFS | F2FS
Video recorder, SSD | SquashFS | XFS
Prototype | ext4, writable | The same

: Examples of choices {#tbl-fs-examples}

::: exercises
1. Do the measurement with your own root file system. Is the order the same?
2. Fill an ext4, an F2FS, and a Btrfs partition of 256 MB up to 100 %, then delete one file. What happens?
3. Make a dm-verity image with `veritysetup format`, change one byte, and read the file concerned.
:::
