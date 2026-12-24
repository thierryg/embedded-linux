# Binary Distributions: Debian, OpenWrt, and Others {#ch-binary-distributions}

If the board has a few hundred megabytes of storage and enough RAM, there is no obligation to compile everything. A binary distribution gives thousands of tested packages and security updates.

## debootstrap {#sec-debootstrap}

[debootstrap]{.idx} installs a minimal Debian or Ubuntu system in a directory:

```
# debootstrap --variant=minbase trixie /srv/rootfs http://deb.debian.org/debian
# chroot /srv/rootfs /bin/bash
```

`chroot` changes the root directory of a process: the shell sees only the new system. It is not a security barrier: root can leave it.

### For another architecture {#sec-debootstrap-foreign}

Installing a package executes its scripts, which call programs of the target. A PC cannot execute them directly. There are two solutions.

**Emulation on the host.** The kernel module [binfmt_misc]{.idx} associates a kind of executable file with an interpreter. Once `qemu-aarch64` is registered for the ELF header of arm64, an Arm program starts like any other:

```
# apt install qemu-user-binfmt binfmt-support debootstrap
# debootstrap --arch=arm64 trixie /srv/rootfs
```

::: history
The workshop presented `qemu-debootstrap`, a script that combined debootstrap, QEMU, and binfmt. It has been removed: debootstrap does the work alone when binfmt is configured. The static emulator no longer needs to be copied into the
tree, since it is registered with the flag `F`, which opens it in advance.
:::

**Second stage on the target.** `--foreign` stops after the extraction. The target executes the rest itself at its first boot. [Lab 16](#lab-16) uses this method, which changes nothing on the host:

```{.sh include="16-debootstrap/first-boot"}
```

[mmdebstrap]{.idx} is a faster alternative, able to work without root privileges and to write directly a tar archive or an ext4 image.

## Reducing and securing the result {#sec-debian-product}

- Delete the caches (`apt clean`), the documentation and translations (`path-exclude` in `/etc/dpkg/dpkg.cfg.d/`).
- Regenerate what must be unique on each device: `/etc/machine-id`, SSH host keys. Images cloned with the same SSH keys are a real vulnerability.
- Freeze the versions: `snapshot.debian.org` serves the state of the archive at a given date, so that the build can be repeated.
- Decide who installs security updates: `unattended-upgrades` on the device, or a new complete image.

## Other systems {#sec-other-distros}

System | Character
---|---
[OpenWrt]{.idx} | For routers: writable overlay on SquashFS, unified configuration (UCI), web interface, small packages (`apk`, which replaced `opkg`)
Alpine | musl and BusyBox, `apk`; small, popular in containers
Gentoo | Source distribution; `crossdev` builds cross toolchains
Linux From Scratch | A book that builds a system by hand: to learn
Raspberry Pi OS, Armbian | Debian adapted to boards; prototypes
Android (AOSP) | Linux kernel with another user space; when the product needs its applications

: Other distributions on embedded boards {#tbl-other-distros}

::: tip
A prototype on Raspberry Pi OS is excellent for proving an idea. It is a trap if it becomes the product: nobody knows any more which packages, which manual changes, and which SD card make the "good" version. From the first series, write a script that builds
the image.
:::

::: exercises
1. Do lab 16. How many packages, how many megabytes? Compare with lab 09 and lab 11.
2. Which processes run in this system? Which could be removed?
:::
