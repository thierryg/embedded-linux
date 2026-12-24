# Contents and Construction of a Root File System {#ch-rootfs}

The [root file system]{.idx} is the tree of files mounted on `/`. The kernel cannot do anything useful without it: it contains init, the C library, the tools,
the configuration, and your application.

## What it must contain {#sec-rootfs-content}

Directory | Content | Remark for an embedded system
---|---|---
`/bin`, `/sbin`, `/usr/bin`, `/usr/sbin` | Programs | Only what is used; often merged into `/usr`
`/lib`, `/usr/lib` | Shared libraries, dynamic loader, `modules/` | Exactly those that the programs need
`/etc` | Configuration | Often the only part that the user changes
`/dev` | Device files | [devtmpfs]{.idx}, filled by the kernel
`/proc`, `/sys` | Views of the kernel | Empty directories where virtual file systems are mounted
`/run`, `/tmp` | Temporary files | tmpfs: lost at power off, no wear of the flash
`/var` | Logs, state, caches | tmpfs, or a writable partition for what must survive
`/root`, `/home` | Home directories | Often reduced to `/root`
`/mnt`, `/media` | Mount points | 

: Standard directories {#tbl-fhs}

The strict minimum is surprisingly small. [Lab 09](#lab-09) produces a system of 2.2 MB, 1.2 MB when compressed, with one program, BusyBox, statically linked, and nine text files.

::: history
The course proposed to "keep only the strictly necessary entries" in a static `/dev`. Since `CONFIG_DEVTMPFS`, the kernel creates the entries of the devices that
really exist. BusyBox `mdev`, or udev, only has to set permissions and names.
:::

### How the kernel and the libraries find each other

A dynamic program names its interpreter, for example `/lib/ld-linux-aarch64.so.1`. This loader reads the list `NEEDED` and searches in the directories of `RUNPATH`, `LD_LIBRARY_PATH`,
`/etc/ld.so.cache` (glibc), then `/lib` and `/usr/lib`. Three errors are typical on a new target:

Message | Cause
---|---
`not found`, though the file exists | The interpreter is missing or is that of another C library
`error while loading shared libraries: libfoo.so.1` | Library absent, or in another directory
`Exec format error` | Program for another architecture, or a script without `#!`
`Illegal instruction` | Compiled for a more recent core

: Typical errors on a new root file system {#tbl-rootfs-errors}

## Choices to make {#sec-rootfs-choices}

1. **C library**: [chapter 5](#ch-libc).
2. **Tools**: BusyBox, or the GNU programs. BusyBox is enough in most products; the GNU versions have more options and take 10 to 50 times more space.
3. **init**: BusyBox init, System V scripts, or systemd ([chapter 15](#sec-init-choice)).
4. **Read-only or writable root**: read-only if possible. The system cannot be damaged by a power cut and each start is identical
   ([chapter 16](#sec-ro-root)).
5. **Package manager on the target or not**: usually not. An image that is replaced as a whole has one version number and can be tested; a set of packages updated
   separately has thousands of combinations.

### System V scripts or BusyBox init {#sec-sysv-or-busybox}

Aspect | System V init | BusyBox init
---|---|---
Runlevels | Yes: `/etc/rc3.d/S20network` | No
`/etc/inittab` | Many options | Four fields, one of them ignored
Scripts | Many; need `grep`, `sed`, `awk` | One `rcS`, which can start others
Cost at start | Many `fork` and `exec` | Small
Service that stops | Only those of `inittab` are restarted | The same

: Two traditional init systems {#tbl-sysv-busybox}

### Dependencies

Vertical
:   A package needs another one: an application needs Qt, which needs a graphics library.

Diagonal
:   An option of one package adds a need elsewhere: LDAP support in a mail server requires OpenLDAP. This explains why two systems with "the same" packages have
    different sizes.

Build-time
:   Tools needed on the *host* to compile: a code generator, a specific version of CMake.

Run-time
:   Programs, services, or data files that a program calls without being linked with them. No tool finds all of them automatically: test.

## How to build it {#sec-rootfs-methods}

Method | Advantages | Disadvantages
---|---|---
By hand, copy of files | You learn everything | Not reproducible; fails at the third library
Private scripts | Adapted to the need | You maintain a build system for ever
[Buildroot](#ch-buildroot), [Yocto](#ch-yocto) | Reproducible, dependencies and licenses managed | Learning; compilation time
[debootstrap](#ch-binary-distributions) and similar | Fast; thousands of packages; security updates | Larger; less control

: Ways to build a root file system {#tbl-rootfs-methods}

A build system works with [recipe]{.idx key="recipe (build system)"}s. A recipe says where the source of a project is, which patches to apply, how to configure, compile, and install it,
on what it depends, and under which license it is. RPM `.spec` files, Debian `rules`, Buildroot `.mk`, and BitBake `.bb` files are all recipes.

### By hand, once {#sec-rootfs-manual}

Do it once to understand. The script of lab 09 has three steps: compile BusyBox, create the tree, make images.

```{.sh include="09-busybox-rootfs/build.sh"}
```

Three details deserve attention:

- **Owner of the files.** The files belong to you, but must belong to root on the target. Each tool has an option: `cpio --owner 0:0`, `mksquashfs -all-root`,
  `mke2fs -E root_owner`. Building as root also works, and one day destroys the host. Build systems use [fakeroot]{.idx}, which makes programs *believe* that they are root.
- **Permissions.** `/tmp` needs the sticky bit (mode 1777); `/etc/shadow` must be 0600; `su` needs the setuid bit.
- **Reproducibility.** Sorting the names (`sort -z`) and removing dates (`gzip -n`, `cpio --reproducible`) gives the same bytes for the same content. Two images can then be compared.

::: exercises
1. In lab 09, compile BusyBox dynamically and add the necessary files. What is the new size?
2. Add the program `supervisor` of [lab 01](#lab-01) as `/init` instead of BusyBox init, with a shell on the console as its service.
3. List the files of your own distribution that would *not* be in your product. How large is what remains?
:::
