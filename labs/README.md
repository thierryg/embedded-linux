# Labs

Twenty-three labs; each directory has a `README.md` and a `Makefile`. Everything runs in QEMU, or on the PC (21, 22).

```sh
make deps                      # packages (Debian, Ubuntu, Mint, Fedora, Red Hat, Gentoo)
make env                       # or: the container described by Dockerfile
make board                     # kernel, root file system, U-Boot
make check-user check-host check-board    # test
```

| Lab | Subject |
|---|---|
| [00-from-2010](00-from-2010/) | Brings the i386 system of the original course (Buildroot 2009.11, Linux 2.6.30, uClibc 0.9.30, BusyBox 1.15) to current versions, and shows what happens to an old kernel configuration. The files in `examples/` are read, never modified. |
| [01-processes](01-processes/) | Creates processes, decodes their status, and supervises services. |
| [02-threads](02-threads/) | Shows a data race and two corrections, then an acquisition thread with a bounded buffer. |
| [03-signals](03-signals/) | Catches, ignores and blocks signals; then handles them without a handler. |
| [04-pipes](04-pipes/) | Does what a shell does for `a | b`, then receives log lines through a named pipe. |
| [05-sysv-ipc](05-sysv-ipc/) | Shared memory with semaphores, a message queue with priorities, and the POSIX equivalent. |
| [06-kernel-module](06-kernel-module/) | A minimal module, then a character driver with its test program. |
| [07-toolchain](07-toolchain/) | Compiles one program with each toolchain found and compares sizes and dynamic loaders. |
| [08-kernel](08-kernel/) | Configures Linux from `allnoconfig` with commented fragments, checks the result, and compiles it. |
| [09-busybox-rootfs](09-busybox-rootfs/) | Builds the smallest useful system: initramfs, ext4 and SquashFS, without root privileges. |
| [10-u-boot](10-u-boot/) | Starts a signed FIT image from U-Boot and shows that an altered image is refused. |
| [11-buildroot](11-buildroot/) | A complete system from one command, with an external tree that contains two packages. |
| [12-network-boot](12-network-boot/) | U-Boot loads the kernel by TFTP; Linux mounts its root file system by NFS. |
| [13-flash](13-flash/) | JFFS2 on NOR, UBI with SquashFS and UBIFS on NAND, overlay and factory reset, on simulated chips. |
| [14-device-tree](14-device-tree/) | Adds a LED, a button and a device to the board with an overlay; a platform driver uses the last one. |
| [15-gpio-i2c-spi](15-gpio-i2c-spi/) | Three programs without a library, on simulated devices. |
| [16-debootstrap](16-debootstrap/) | Installs Debian 13 for arm64 in two stages, without registering an emulator on the host. |
| [17-realtime](17-realtime/) | Periodic real-time thread that measures its own latency, on two kernels. |
| [18-full-chain](18-full-chain/) | The complete chain in QEMU: U-Boot, Linux, uClibc-ng, BusyBox and an application, with a boot menu and a rescue system. |
| [19-uboot-env](19-uboot-env/) | The U-Boot environment in flash, read and changed from Linux; one-time start, automatic return after a failed update. |
| [20-x86-uefi](20-x86-uefi/) | An x86-64 PC started by our own MBR, by UEFI, by UEFI then U-Boot, and by U-Boot as firmware. |
| [21-security](21-security/) | Certificates, TLS 1.3, signed images and updates, dm-verity, PKCS#11, capabilities, seccomp; each protection is attacked. |
| [22-integration](22-integration/) | One library and two programs cross-compiled with Meson, Make and CMake; then a bug hunt with strace, ltrace, gdb and valgrind. |

- `env.sh`: versions, directories (`LAB_WORK`, default `~/embedded-lab`), common functions
- `sha256sums`: checksums of the archives
- `reference/`: complete configurations and boot logs of the systems built
- `../cache/`: archives of the sources (`LAB_CACHE`), used before the network
- `common/`: shared rules and scripts
