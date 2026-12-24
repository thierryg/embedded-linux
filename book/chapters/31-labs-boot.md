# Labs 10 to 12: U-Boot, Buildroot, Network {#ch-labs-boot}

## Lab 10: U-Boot and Signed Images {#lab-10}

**Goal.** Start the board from its boot loader; group kernel, device tree, and initramfs in one signed file; prove that a modified file is refused.

**You need** labs 08 and 09. **Files.** `labs/10-u-boot/`: `uboot.config`, `image.its`, `build.sh`, `run.sh`, `test.sh`.

### Step 1: compile

`qemu_arm64_defconfig` plus our fragment. QEMU starts `u-boot.bin` in place of a firmware (`-bios`). Start it without a disk and explore: `help`, `bdinfo`, `printenv`, `dm tree`, `virtio info`.

### Step 2: keys and control device tree

Create an RSA key. Extract the device tree of the machine. `mkimage -K` writes the **public** key in it; U-Boot reads it from there. On a real board this tree is compiled in U-Boot, which is itself verified by the Boot ROM.

### Step 3: image

`mkimage -f image.its -k keys -K control.dtb -r image.itb`. Look at the result: `mkimage -l image.itb`.

### Step 4: disk

`genimage` creates a FAT partition and the partition table, without `mount` or root privileges.

```{.sh include="10-u-boot/build.sh"}
```

### Step 5: start and attack

```
$ make run
U-Boot 2026.10-lab (Dec 24 2026 - 11:25:38 +0000)
Hit any key to stop autoboot: 0
7309958 bytes read in 9 ms (774.6 MiB/s)
## Loading kernel (any) from FIT Image at 48000000 ...
   Using 'lab' configuration
   Verifying Hash Integrity ... sha256,rsa2048:dev+ OK
…
Starting kernel ...
system ready after 2.90 s
$ ./run.sh disk-bad.img
   Verifying Hash Integrity ... sha256 error!
Bad hash value for 'hash-1' hash node in 'kernel' image node
```

**Two failures met while writing this lab**, useful to know:

- The load address `0x50000000` was just after the end of the 256 MB of memory ([explanation](#sec-uboot-addresses)).
- The kernel stopped without a message after `Starting kernel ...`. With `earlycon`, the trace pointed to the GPIO controller: the device tree described a machine slightly different from the real one ([explanation](#sec-dt-overlays)).

**Questions.** (1) In `test.log`, what do the signs `+` and `-` after the name of the key mean? (2) At the prompt, start a kernel with `booti` without any verification. What must be changed for a product?

**Answers.** (1) `+` means verified, `-` failed. (2) Disable the prompt (`CONFIG_AUTOBOOT_KEYED` with a secret, or `bootdelay=-2`) and the commands that start unsigned images.

## Lab 11: Buildroot with Your Own Packages {#lab-11}

**Goal.** Obtain with one command a system that contains your application, in a project separate from Buildroot, with the current versions of all components.

**Files.** `labs/11-buildroot/`: `build.sh` and `external/` ([description](#sec-br-external)).

1. Execute `./build.sh`. The first time, Buildroot compiles its toolchain: 52 minutes for this book, with two systems built in parallel on a PC with 16 threads. Meanwhile, read `build.log` and the directory `external/`.
2. `make run`, log in as `root`, without a password.
3. From the host: `curl http://127.0.0.1:8080/` reaches `labd` on the board.
4. Change the interval in `/etc/labd.conf` and execute `/etc/init.d/S80labd reload`.
5. Change `labd.c`, then `./build.sh arm64 labd-rebuild all`. Only a few seconds are necessary.
6. Execute `./build.sh arm64 graph-size`, `legal-info`, and `savedefconfig`.

```
# labinfo
compiler: gcc 15.3.0
pointers: 64 bits, little endian
C library: uClibc-ng 1.0.60
kernel: Linux 7.3.11-lab on aarch64
# df -h /
Filesystem                Size      Used Available Use% Mounted on
/dev/root                25.6M      2.0M     21.3M   9% /
```

The daemon is a complete example of a small embedded service:

```{.c include="11-buildroot/external/package/labd/src/labd.c"}
```

**Questions.** (1) Why does the daemon run as the user `labd`? Could it still blink a LED in `/sys`? (2) Remove the package `labinfo` from the configuration and build. Is the program still in the image?

**Answers.** (1) An error in its network code gives the attacker the rights of `labd`, not of root. The file `brightness` belongs to root: a rule of `mdev`, or an init script, must change its group. (2) Yes, until the next complete build: Buildroot does not remove files from `target/`.

**Going further.** Replace `BR2_TOOLCHAIN_BUILDROOT_UCLIBC` with `…_MUSL` or `…_GLIBC` in a copy of the defconfig, and complete [the table of sizes](#tbl-libc-sizes).

## Lab 12: Network Boot {#lab-12}

**Goal.** Load the kernel by TFTP and mount the root file system by NFS. Nothing but U-Boot is on the board.

**You need** labs 08 to 10. The NFS server needs root: use the container, with one additional capability.

```
$ docker run --rm -it --cap-add DAC_READ_SEARCH \
      -v "$PWD:/book" -v embedded-lab:/work embedded-lab
# cd 12-network-boot && ./test.sh
```

QEMU provides DHCP and TFTP on its private network, where the host has the address 10.0.2.2. [NFS-Ganesha]{.idx}, a server in user space, avoids using the NFS server of your kernel. On a real network, use the files `dnsmasq.conf` and `exports`.

Do it by hand once. Terminal 1 (in the container): `./server.sh start`, then `./run.sh`, or start QEMU yourself, interrupt U-Boot, and type:

```
=> dhcp 0x48000000
=> setenv bootargs console=ttyAMA0 root=/dev/nfs ip=dhcp nfsroot=10.0.2.2:/target,vers=4.2,tcp rw
=> booti 0x48000000 - ${fdtcontroladdr}
```

```
# mount | grep ' / '
10.0.2.2:/target on / type nfs4 (rw,relatime,vers=4.2,…,addr=10.0.2.2)
# echo written by the board > /root/proof
```

The file appears immediately in `$LAB_WORK/out/netboot/rootfs/root/` on the host.

**Questions.** (1) The kernel sends a second DHCP request although U-Boot already had an address. Why? (2) Replace `ip=dhcp` with a fixed address. (3) Copy a program compiled a minute ago in the exported directory and execute it on the board. Compare with the steps needed in lab 09.

**Answer 1.** Nothing passes from U-Boot to Linux except the command line and the device tree. A script can transmit it: `ip=${ipaddr}:${serverip}::${netmask}::eth0:off`.

```{.sh include="12-network-boot/netboot.exp"}
```
