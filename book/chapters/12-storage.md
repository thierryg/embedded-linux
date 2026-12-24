# Storage and File Systems {#ch-storage}

An embedded system is switched off by pulling the plug. Its storage wears out, and is sometimes smaller than one photograph. These facts make the choice of file systems a design
decision, not a default.

## Two kinds of flash {#sec-flash-kinds}

![Raw flash and managed flash](figures/ch12-stacks.pdf){#fig-storage-stacks width=95%}

**Raw flash** (NOR, NAND) is directly connected to the processor. The software must erase before writing, avoid bad blocks, correct errors, and distribute the wear. Linux represents
it by the [MTD]{.idx} subsystem (*Memory Technology Device*).

**Managed flash** (eMMC, SD cards, USB sticks, SSD) contains NAND *and a controller* that does all this and presents ordinary sectors. For Linux these are disks: no MTD, no JFFS2, no
UBIFS. Use ext4, F2FS, SquashFS, or EROFS.

::: warning
The quality of the hidden controller varies greatly. Consumer SD cards may lose data that was already written when the power is cut. For a product, choose an industrial eMMC or card, and test
with real power cuts, thousands of times.
:::

## MTD {#sec-mtd}

```
# cat /proc/mtd
dev:    size   erasesize  name
mtd0: 00040000 00010000 "u-boot"
mtd1: 00010000 00010000 "env"
mtd2: 00600000 00010000 "kernel"
```

[MTD]{.idx} (*Memory Technology Devices*) gives the same interface to memories of different kinds. Three layers:

1. **Chip drivers**: NOR with a parallel bus (`cfi_cmdset_0001`, `0002`), SPI NOR (`spi-nor`), NAND controllers, but also ROM and RAM, and simulated chips for tests (`mtdram`, `nandsim`: [lab 13](#lab-13)).
2. **MTD core**: partitions, erase, bad blocks, error correction.
3. **Users**: JFFS2, UBI, and the devices below. `FTL` and `NFTL` are software translation layers that present a disk; they were made for PCMCIA cards and the DiskOnChip. Do not use them in a new design.

Memory cards, USB sticks, eMMC, and SSDs are *not* MTD devices: their translation layer is in their controller.

- `/dev/mtdN` is a character device with special operations (erase, bad blocks). The tools of `mtd-utils` use it: `flash_erase`, `flashcp`, `nandwrite`, `mtdinfo`.
- `/dev/mtdblockN` presents a block device, without wear leveling and without management of bad blocks. Read-only use on NOR is acceptable; never write a normal file system through it.

Partitions are not stored on the flash. They come from the device tree (`fixed-partitions`) or from the command line:

```
mtdparts=spi0.0:256k(u-boot),64k(env),6m(kernel),-(rootfs)
```

`cp` or `dd` cannot write a flash that is not erased: use `flashcp image /dev/mtd2` for NOR, and `flash_erase` then `nandwrite -p` for raw NAND.

## File systems for raw flash {#sec-flash-fs}

### JFFS2

[JFFS2]{.idx} (*Journalling Flash File System 2*) is a log: every modification is a new node written at the end, compressed, with a checksum. A garbage collector frees the
blocks that contain only old nodes. It works directly on MTD and resists power cuts. It compresses with zlib, LZO, `rtime`, or `rubin`, chosen block by block. Its weakness is the mount time: the whole partition is scanned to rebuild the
tree in memory, so time and RAM grow with the size. Use it for a few megabytes of NOR.

### UBI and UBIFS {#sec-ubi}

[UBI]{.idx} (*Unsorted Block Images*) is a volume manager for raw flash, comparable to LVM. It presents *logical* erase blocks that are always good, and moves them on the physical flash to spread the
wear and to escape blocks that become bad. [UBIFS]{.idx} is the file system that runs on a UBI volume: it keeps its index on flash, so mounting is fast whatever the size, and it uses write-back
caching, so it is much faster than JFFS2.

![Layers of a UBI system](figures/ch12-ubi.pdf){#fig-ubi width=90%}

```
# ubiattach -m 3                          # scan partition mtd3, create /dev/ubi0
# ubimkvol /dev/ubi0 -N data -s 16MiB
# mount -t ubifs ubi0:data /mnt
```

The geometry matters when images are prepared on the host. UBI stores two headers at the start of each block, each in its own page, so a logical block is smaller than a physical one:

$$128\ \mathrm{KiB} - 2 \times 2\ \mathrm{KiB} = 126{,}976\ \mathrm{bytes}$$

Some NAND chips accept partial writes (*sub-pages* of 512 bytes). UBI then puts both headers in one page, and the logical block becomes 129,024 bytes. [Lab 13](#lab-13) met this difference:

```
UBIFS error (ubi0:1 pid 106): ubifs_read_superblock: LEB size mismatch:
126976 in superblock, 129024 real
```

The offset of the second header must be the same in `ubinize -O` and at attachment, `ubiattach -O 2048` or `ubi.mtd=3,2048`.

::: history
The course placed [LogFS]{.idx} next to UBIFS as a successor of JFFS2 "not yet integrated officially". It entered the kernel in 2.6.34, found few users, and was removed in Linux 4.10. UBIFS won.
The benchmark of the slides already showed why: for a 16 MB partition, JFFS2 needed nearly 10 seconds to mount and list the files, LogFS and UBIFS a fraction of a second.
:::

## Read-only compressed file systems {#sec-ro-fs}

File system | Limits | Use
---|---|---
[cramfs]{.idx} | Files up to 16 MB, about 256 MB in total, no real dates | Historical; can execute in place on systems without MMU
[SquashFS]{.idx} | 2^64^ bytes | The standard choice: gzip, LZ4, XZ, Zstandard; blocks of 128 KB by default, up to 1 MB
[EROFS]{.idx} | Very large | Faster random reads than SquashFS; Android, containers

: Compressed read-only file systems {#tbl-ro-fs}

All three need a block device. On raw NAND, put them on a UBI volume through `ubiblock`, which tolerates bad blocks; `mtdblock` does not.

```
$ mksquashfs rootfs/ rootfs.squashfs -all-root -comp xz
$ mkfs.erofs -zlz4hc --all-root rootfs.erofs rootfs/
```

::: history
The slides listed for cramfs user IDs reduced to 16 bits and group IDs to 8 bits. This is still true, and one more reason not to use it. The `mkcramfs` command is called `mkfs.cramfs` today.
:::

## File systems for managed flash and disks {#sec-block-fs}

File system | Largest file / volume (4 KB blocks) | Characteristics
---|---|---
[ext4]{.idx} | 16 TB / 1 EB | Journal, extents; safe default. Its driver also mounts ext2 and ext3
[F2FS]{.idx} | about 4 TB / 16 TB | Log structure designed for flash with a controller
Btrfs | 16 EB | Checksums, snapshots, compression; heavier
FAT, exFAT | 4 GB file limit (FAT) | Exchange with other systems; boot partitions. No journal, no permissions

: File systems on block devices {#tbl-block-fs}

ext4 is the third generation. *ext2* (1993) has no journal: after a power cut, a complete check is necessary. *ext3* adds the journal. *ext4* (Linux 2.6.28) adds extents, a faster check, and *[delayed allocation]{.idx}*: the place of the data is chosen when they are written, not when the program calls `write()`. This gives less fragmentation and less wear, but data written without `fsync()` remain longer in memory.

The ext4 options that matter in a product:

- `data=ordered` (default): the data reach the disk before the metadata that refer to them.
- `noatime`: do not write each time a file is *read*.
- `commit=30`: group the writes; up to 30 seconds of work can be lost.

A journal protects the *structure* of the file system, not the content of your file. An application that replaces a configuration file must do it in this order:

```{.c}
int fd = open("conf.tmp", O_WRONLY | O_CREAT | O_TRUNC, 0644);
write_all(fd, data, size);          /* a loop: write() can be partial */
fsync(fd);                          /* the data are on the disk */
close(fd);
rename("conf.tmp", "conf");         /* atomic: old or new, never half */
fsync(directory_fd);                /* the name too */
```

::: history
The course converted ext2 to ext3 "with `mke2fs`". That would format the disk. The command that adds a journal is `tune2fs -j`. The separate ext3 driver was removed in Linux 4.3; ext4 replaces it.
:::

## File systems in memory {#sec-ram-fs}

- **[tmpfs]{.idx}**: grows and shrinks with its content, has a maximum size (half of the RAM by default), and can go to swap. This is the one to use. *Always give a size*: `mount -t tmpfs -o size=8m tmpfs /run`. It can be changed later without losing the files: `mount -o remount,size=16m /run`. Older programs write in `/var/run` and `/var/lock`: make them symbolic links to `/run`.
- **[ramfs]{.idx}**: the same without a limit: a program that writes too much takes all the memory and blocks the system.
- **RAM disk** (`/dev/ram0`): a block device of fixed size that must be formatted. The data exist twice, in the disk and in the page cache. Useless today, except for tests.

## Swap and compressed memory {#sec-swap}

A swap partition on flash wears it and makes response times unpredictable. If memory is short, [zram]{.idx} is better: a compressed block device *in memory*, used as swap.

```
# modprobe zram; echo zstd > /sys/block/zram0/comp_algorithm
# echo 128M > /sys/block/zram0/disksize; mkswap /dev/zram0; swapon /dev/zram0
```

Decide with three questions: what is the storage (never swap to raw flash, an SD card, or a small eMMC; a disk is suitable), how much RAM remains free with all the applications, and what must happen in case of a memory leak? Swap only delays this last moment. `CONFIG_SWAP=n` removes the function.

Without any swap, the kernel can still free the pages of programs, since it can read them again from their files. When nothing remains to be freed, the *OOM killer* terminates a process.

## A read-only root and a writable layer {#sec-ro-root}

The most robust architecture separates what the manufacturer delivers from what the user changes:

![Read-only root with an overlay](figures/ch12-overlay.pdf){#fig-overlay width=90%}

```
# mount -t squashfs /dev/ubiblock0_0 /ro
# mount -t ubifs ubi0:data /rw
# mount -t overlay -o lowerdir=/ro,upperdir=/rw/upper,workdir=/rw/work overlay /newroot
```

[overlayfs]{.idx} presents the union: a read comes from the upper layer if the file exists there, otherwise from the lower one; a write copies the file up first. Emptying the upper layer is a *factory reset*. The
danger: after an update, an old modified copy in the upper layer continues to hide the new file. It is safer to put the overlay only on `/etc`, or to use a separate `/data` partition and
symbolic links.

## Choosing {#sec-choose-fs}

Before the table, five questions about *each* group of files: must they be **written**? must they **survive** a restart? must they survive a **power cut** during a write? is **compression** useful? who spreads the **wear**, the file system or the controller? The answers are often different for the system, the settings, the logs, and the user data: use several partitions.

Question | Answer
---|---
Raw NOR, a few MB, some writes | JFFS2
Raw NAND | UBI, with UBIFS (writable) and SquashFS on `ubiblock` (read-only)
eMMC, SD: system | SquashFS or EROFS, or ext4 mounted read-only
eMMC, SD: data | ext4 or F2FS
Temporary data | tmpfs
Exchange with a PC | FAT, exFAT

: Which file system? {#tbl-choose-fs}

The example of the course, a NOR flash of 4 MB, is still a good exercise:

Partition | Size of 2010 | Today
---|---|---
Boot loader | 256 KB, raw | 512 KB, and its environment twice in two blocks (a cut during `saveenv` must not lose it)
Kernel | 640 KB, raw | 2 to 4 MB, FIT image with hashes
Read-only system | 2 MB, cramfs | SquashFS with XZ
Data | 1.2 MB, JFFS2 | JFFS2, unchanged

: A flash of 4 MB, then and now {#tbl-flash-layout}

A current kernel no longer fits with the rest in 4 MB; 16 MB is the practical minimum, and 8 MB is a heroic one. For a product that is updated in the field, everything except the data exists twice:
see [chapter 33](#sec-updates).

::: exercises
1. Do [lab 13](#lab-13). Then fill the UBIFS volume and measure what `df` announces with compressible and random data.
2. Write a program that writes a counter with the method of this chapter, kill QEMU at a random time, restart, and check the file. Remove the first `fsync()` and repeat.
3. Compare the size of the root file system of lab 09 with SquashFS (gzip, xz, zstd) and EROFS (lz4hc).
:::
