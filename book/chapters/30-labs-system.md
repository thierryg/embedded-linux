# Labs 07 to 09: Toolchain, Kernel, Root File System {#ch-labs-system}

## Lab 07: Toolchains and C Libraries Compared {#lab-07}

**Goal.** Compile the same program with several toolchains and compare sizes, dynamic loaders, and compatibility.

**You need** the cross compiler of the distribution. The uClibc-ng toolchains come from [lab 11](#lab-11); the script skips those that are missing.

1. Compile `hello.c` for arm64, dynamically then statically, with `-Os -s`. Compare the sizes.
2. Execute the static program with `qemu-aarch64`. Execute the dynamic one: what is missing? Use `-L`.
3. With `readelf -l` and `-d`, find the interpreter and the needed libraries.
4. Do the same with `musl-gcc` and the compiler made by Buildroot.

```
$ make check
== glibc: aarch64-linux-gnu, gcc 14.2.0
   dynamic     67704 bytes
   static     663568 bytes
      [Requesting program interpreter: /lib/ld-linux-aarch64.so.1]
glibc 2.41, gcc 14.2.0, 64-bit pointers, PID 29, Thu Dec 24 11:31:39 2026
   libc.so.6                 1716696 bytes
   ld-linux-aarch64.so.1      201416 bytes
…
== uclibc-arm64: aarch64-buildroot-linux-uclibc, gcc 15.3.0
   dynamic      5792 bytes
   static      71432 bytes
      [Requesting program interpreter: /lib/ld-uClibc.so.0]
uClibc-ng 1.0.60, gcc 15.3.0, 64-bit pointers, PID 70, Thu Dec 24 11:31:40 2026
```

**Question.** You copy the glibc program to the uClibc-ng system of lab 11. The file is there, it is executable, and the shell says `not found`. Why?

**Answer.** The *interpreter* `/lib/ld-linux-aarch64.so.1` does not exist on that system.

```{.sh include="07-toolchain/compare.sh"}
```

## Lab 08: A Minimal Kernel {#lab-08}

**Goal.** Configure a kernel from nothing, understand why each option is there, compile it, and start it.

### Step 1: get the sources

The script downloads Linux 7.3.11 and checks its SHA-256. By hand:

```
$ curl -O https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.3.11.tar.xz
$ curl https://cdn.kernel.org/pub/linux/kernel/v7.x/sha256sums.asc | grep linux-7.3.11.tar.xz
```

### Step 2: configure

1. `make ARCH=arm64 allnoconfig` gives a kernel that starts and prints nothing. Try it.
2. Add blocks one at a time, in the order of `virt.config`: general functions, ELF programs, initramfs, console, devices, file systems, network. After each one, start QEMU: what works now?
3. Verify that each option requested is really in `.config`.

The complete script does this verification:

```{.sh include="08-kernel/build.sh"}
```

The first run printed, among other lines:

```
not set as requested: CONFIG_VIRTIO_NET=y
not set as requested: CONFIG_NFS_FS=y
```

`VIRTIO_NET` needs `NET_CORE`, and `NFS_FS` needs `FILE_LOCKING`; `allnoconfig` had removed both.

### Step 3: build and start

```
$ labs/08-kernel/build.sh
   text    data     bss     dec     hex filename
8842803 3710374  278432 12831609  c3cb79 …/build/kernel/vmlinux
$ labs/common/run-qemu.sh              # needs lab 09 for the initramfs
```

Without an initramfs or a disk, the kernel stops with `Unable to mount root fs`: this is the proof that it works.

### Step 4: the real-time version

`build.sh rt` adds a fragment of a few lines, in another build directory with the same sources.

**Questions.** (1) Which option makes the largest difference in size? Try to remove `CONFIG_FTRACE`, `CONFIG_KALLSYMS`, and `CONFIG_NFS_FS`. (2) Start with `-m 32M`. (3) Why does `/proc/config.gz` exist on this board?

## Lab 09: A BusyBox Root File System {#lab-09}

**Goal.** Build by hand the smallest useful system, in three forms: initramfs, ext4, SquashFS.

1. Compile BusyBox statically. Look at the result with `file` and `ls -lh`.
2. Create the directories, install the links, write `inittab`, `rcS`, and `passwd`. The files are in `skeleton/`.
3. Make the cpio archive and start it: `make run`. Press Enter to get the shell. Ctrl+A X leaves QEMU.
4. Make an ext4 image and a SquashFS image *without being root*. Start them: `make run-ext4`, `make run-squash`.
5. On the SquashFS version, try to create a file in `/etc`, then in `/tmp`. Explain.

```
$ make check
system ready after 3.11 s
    inet 10.0.2.15/24 scope global eth0
nameserver 10.0.2.3
PID   USER     TIME  COMMAND
    1 root      0:00 init
…
              total        used        free      shared  buff/cache   available
Mem:         243220       17348      222460        2472        3412      219992
lab 09: OK
```

Image | Size
---|---:
Directory tree | 2.2 MB
`initramfs.cpio.gz` | 1.2 MB
`rootfs.squashfs` (XZ) | 972 KB

: The same system in three forms {#tbl-lab09-sizes}

**Experiments.**

- Make `/etc/inittab` empty. What does init do?
- Remove the execution bit of `rcS`.
- Remove `CONFIG_DEVTMPFS_MOUNT` from the kernel, and start on ext4. `Warning: unable to open an initial console` appears: `/dev/console` did not exist yet when init started.
- Replace init with the supervisor of lab 01: `rdinit=/lab/supervisor`.

**Question.** Why does the first process of the initramfs start with `/init`, a link to `/sbin/init`, but not that of the disk?

**Answer.** The kernel looks for `/init` only in the initramfs. If it is absent, the kernel tries to mount `root=`.
