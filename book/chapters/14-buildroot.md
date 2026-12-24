# Buildroot {#ch-buildroot}

[Buildroot]{.idx} builds a complete system from source with one command: the toolchain, the root file system, the kernel, the boot loader, and the images. It is a set of Makefiles with the
configuration interface of the kernel. Its strength is simplicity: a developer who knows `make` can read all of it.

## First system {#sec-br-first}

```
$ tar xf buildroot-2026.11.tar.xz && cd buildroot-2026.11
$ make list-defconfigs
$ make qemu_aarch64_virt_defconfig
$ make menuconfig
$ make                              # 20 minutes to more than one hour
$ ls output/images
```

Buildroot downloads the source of each package, checks its hash, extracts it, applies patches, configures, compiles, and installs. A new version appears every three months, in February, May,
August, and November; the February version receives corrections for longer and is the one to choose for a product.

Menu | What is decided there
---|---
Target options | Architecture, processor, ABI, floating point
Toolchain | Built by Buildroot, or external; C library; kernel headers; C++ support
Build options | Download directory, optimization, `ccache`, reproducible build
System configuration | Host name, init system, root password, `/dev` management, overlay, scripts
Kernel, Bootloaders | Version, configuration, device tree; U-Boot
Target packages | More than 3,000 packages
Filesystem images | ext4, SquashFS, UBIFS, cpio, tar…
Host utilities | Tools for the PC: QEMU, genimage…

: The Buildroot menus {#tbl-br-menus}

## Directories {#sec-br-directories}

Directory | Content
---|---
`package/` | One subdirectory per package: `Config.in`, `.mk`, `.hash`, patches
`configs/` | Ready configurations (`*_defconfig`)
`board/` | Files specific to a board
`dl/` | Downloaded archives (`BR2_DL_DIR` to share them)
`output/build/` | One directory per package: where to look when a build fails
`output/host/` | Tools for the PC, among them the toolchain and its sysroot
`output/staging/` | Link to the sysroot: headers and libraries *for compiling*
`output/target/` | *Almost* the root file system: no owners, no device nodes
`output/images/` | The result: kernel, images

: Buildroot directories {#tbl-br-directories}

::: warning
Do not use `output/target/` as a root file system (over NFS, for example): the owners and special permissions are applied only when the images are made. Extract `rootfs.tar` instead. The file
`THIS_IS_NOT_YOUR_ROOT_FILESYSTEM` reminds you of it.
:::

::: history
In the version of 2009 used by the course, `target/`, `toolchain/`, and `project_build_*` were organized differently, and variables such as `LINUX26_CONFIG_FILE` or `BUILDROOT_COPYTO` were given on the command line. Today everything
is in the configuration: `BR2_LINUX_KERNEL_CUSTOM_CONFIG_FILE`, `BR2_ROOTFS_POST_IMAGE_SCRIPT`, and so on.
:::

## A project outside Buildroot {#sec-br-external}

Do not modify the Buildroot tree: updating it would become difficult. Put your files in a separate directory and declare it with [`BR2_EXTERNAL`]{.idx key="BR2\_EXTERNAL"}:

```
$ make -C buildroot-2026.11 O=$PWD/build BR2_EXTERNAL=$PWD/external emblab_arm64_defconfig
$ make -C build
```

![The external tree of lab 11](figures/ch14-external.pdf){#fig-br-external width=95%}

The configuration of the lab, complete, is short:

```{.sh include="11-buildroot/external/configs/emblab_arm64_defconfig"}
```

- `BR2_GLOBAL_PATCH_DIR` contains patches and hashes for our version of the kernel, and `BR2_DOWNLOAD_FORCE_CHECK_HASHES` refuses any archive without a known hash.
- `BR2_ROOTFS_OVERLAY` is a directory copied over the target at the end: simple files, such as `/etc/motd`.
- `make savedefconfig` updates this file from the current configuration.

### More flexible than the versions offered {#sec-br-override}

Buildroot 2026.11 contains uClibc-ng 1.0.59; the lab uses 1.0.60. A file `local.mk` in the build directory replaces the source of any package by a local directory:

```
UCLIBC_OVERRIDE_SRCDIR = /work/src/uClibc-ng-1.0.60
```

This is mainly a tool for *developing* a package: after a change, `make uclibc-rebuild` copies the directory and compiles only what changed. Buildroot then skips its own patches; we checked that six of the
seven patches provided for uClibc-ng 1.0.59 are already in 1.0.60 (the seventh concerns 32-bit RISC-V).

## Adding a package {#sec-br-package}

Two files describe a package. `Config.in` for the menu:

```{.sh include="11-buildroot/external/package/labd/Config.in"}
```

and the recipe, here for a project with a simple Makefile:

```{.makefile include="11-buildroot/external/package/labd/labd.mk"}
```

- The name of the directory, the prefix of the variables in capitals, and the name in `BR2_PACKAGE_…` must agree.
- `_SITE_METHOD` can be `local`, `git`, `wget`… For a download, add a file `labd.hash` with the SHA-256.
- `$(TARGET_CONFIGURE_OPTS)` contains `CC`, `CFLAGS`, `LDFLAGS`, etc. for the target.
- The commands of a rule start with a **tab**.
- `_DEPENDENCIES` lists the packages to build before, `host-pkgconf` for example.

For a project that uses the autotools, almost nothing remains:

```{.makefile include="11-buildroot/external/package/labinfo/labinfo.mk"}
```

Other infrastructures exist for CMake (`cmake-package`), Meson, Python, Rust (`cargo-package`), Go, and kernel modules (`kernel-module`).

::: history
The macros `GENTARGETS` and `AUTOTARGETS` of the course are now `generic-package` and `autotools-package`, without arguments. The example of the slides also mixed `MYAPP_BUILD_CMD` and `MYAPP_INSTALL_TARGET_CMD`; the names end
with `_CMDS`. A misspelled variable gives no error: the step is simply empty.
:::

## Everyday commands {#sec-br-commands}

Command | Action
---|---
`make <pkg>-rebuild` | Compile again from the build step
`make <pkg>-reconfigure` | Restart from the configuration step
`make <pkg>-dirclean` | Delete the directory of the package: the next build starts from zero
`make linux-menuconfig`, `busybox-menuconfig`, `uclibc-menuconfig` | Configure a component
`make linux-update-defconfig` | Save this configuration in your tree
`make graph-depends`, `graph-size`, `graph-build` | Diagrams of dependencies, sizes, and times
`make legal-info` | Collect licenses and sources ([chapter 34](#ch-licenses))
`make pkg-stats` | Versions and known vulnerabilities
`make sdk` | Relocatable toolchain for application developers
`make source` | Only download

: Useful Buildroot commands {#tbl-br-commands}

::: tip
Buildroot does not follow the consequences of a change of configuration. If you remove a package, its files stay in `target/`; if you change an option of the toolchain, nothing is compiled again. When in doubt, `make clean all`.
The complete build is the only one that proves something: let a server do it every night.
:::

::: exercises
1. Do [lab 11](#lab-11). Change the message of `labd`, and update only this package in the image.
2. Add a package for the program `sensor` of [lab 02](#lab-02).
3. Use `make graph-size`. Which package is the largest? Can it be reduced?
:::
