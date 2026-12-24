# PTXdist {#ch-ptxdist}

[PTXdist]{.idx} is a build system written and maintained since 2003 by Pengutronix, a German company that also contributes to Linux and Barebox [@ptxdist]. It started from an early version of Buildroot, and kept the idea: Kconfig to choose, make to build. It then took another direction: *reproducing and maintaining* an industrial product during ten years or more.

- License: GPL-2.0, for the tool itself; each package keeps its own.
- Repository: `https://git.pengutronix.de/git/ptxdist`; one release per month (2026.12.0 when this chapter was written).
- Example of a complete project: *DistroKit*, `https://git.pengutronix.de/git/DistroKit`.
- Toolchains: *OSELAS.Toolchain*, `https://git.pengutronix.de/git/OSELAS.Toolchain`.

::: note
This chapter comes from the sources and the documentation of PTXdist 2026.12.0 and DistroKit 2026.05.0. No lab builds a system with it, and we did not execute the commands.
:::

## Concepts {#sec-ptx-concepts}

![A PTXdist project](figures/ch15-ptxdist.pdf){#fig-ptxdist width=100%}

File | Content | Command
---|---|---
`ptxconfig` | User space: programs, libraries, options | `ptxdist menuconfig`
`platformconfig` | Hardware: architecture, kernel, boot loader, images | `ptxdist platformconfig`
`collectionconfig` | Optional: a subset of the packages, for a variant of the product | `ptxdist menuconfig collection`

: The three configurations {#tbl-ptx-configs}

The separation is the strong idea: the same `ptxconfig` serves several `platformconfig`. DistroKit thus has one user space and four platforms: `v7a`, `v7a_noneon`, `v8a`, and `x86_64`. One `v8a` platform produces images for boards of several manufacturers: BeaglePlay, i.MX8M evaluation boards, i.MX93, ROCK 3A, ESPRESSObin.

A project contains only what is specific to it. PTXdist looks for each file (rule, patch, configuration) first in the platform, then in the project, then in its own directory: to modify a package, copy its rule in `rules/` and change it.

## Everyday use {#sec-ptx-use}

```
$ git clone https://git.pengutronix.de/git/ptxdist && cd ptxdist
$ ./autogen.sh && ./configure --prefix=$HOME/ptx && make && make install

$ cd DistroKit
$ ptxdist select configs/ptxconfig
$ ptxdist platform configs/platform-v8a/platformconfig
$ ptxdist go                        # build everything
$ ptxdist images                    # disk images
$ ptxdist kernelconfig              # menuconfig of the kernel
$ ptxdist clean libubootenv; ptxdist targetinstall libubootenv
$ ptxdist nfsroot                   # export the root file system, without root rights
$ ptxdist licensecheck              # have the license files changed?
```

Several versions of PTXdist can be installed side by side; the project records the one it uses. This is important when a product of 2019 must be corrected in 2026.

## A package {#sec-ptx-package}

A package has two files, as in Buildroot. The menu, `rules/labinfo.in`:

```
## SECTION=applications

config LABINFO
        tristate
        prompt "labinfo"
        help
          Shows information about the system.
```

And the rule, `rules/labinfo.make`:

```{.make}
PACKAGES-$(PTXCONF_LABINFO) += labinfo

LABINFO_VERSION := 1.0
LABINFO         := labinfo-$(LABINFO_VERSION)
LABINFO_URL     := file://local_src/labinfo
LABINFO_DIR     := $(BUILDDIR)/$(LABINFO)
LABINFO_LICENSE := MIT

LABINFO_CONF_TOOL := autoconf

$(STATEDIR)/labinfo.targetinstall:
        @$(call targetinfo)
        @$(call install_init, labinfo)
        @$(call install_fixup, labinfo, PRIORITY, optional)
        @$(call install_fixup, labinfo, SECTION, base)
        @$(call install_fixup, labinfo, AUTHOR, "The team")
        @$(call install_fixup, labinfo, DESCRIPTION, missing)
        @$(call install_copy, labinfo, 0, 0, 0755, -, /usr/bin/labinfo)
        @$(call install_finish, labinfo)
        @$(call touch)
```

`ptxdist newpackage src-autoconf-prog` generates both, and even a skeleton of the program. The stages are `get`, `extract`, `prepare`, `compile`, `install`, and **`targetinstall`**. The last one is the great difference from Buildroot: *nothing* arrives on the target without a line that names the file, its owner, and its rights. It is more work, but there are no documentation, headers, or forgotten programs in the product. The result is an `ipkg` package, from which the images are made.

## Buildroot or PTXdist? {#sec-br-vs-ptx}

Criterion | Buildroot 2026.11 | PTXdist 2026.12.0
---|---|---
Origin | uClibc developers, 2001 | Pengutronix, 2003, from Buildroot
License | GPL-2.0+ | GPL-2.0
Language | Kconfig, make, shell | Kconfig, make, shell
Packages | about 3,000 | 1,240 rule files
Configuration | One `.config` for everything | User space, hardware, and variant separate
Project outside the tool | `BR2_EXTERNAL` | Always: this is the normal way
Toolchain | Built, or external | Always separate, prebuilt
C library | glibc, uClibc-ng, musl | glibc above all
Files on the target | All that `make install` installs, minus a general cleanup | Only those listed
Packages on the target | No | ipkg used internally; possible
After an option change | Often a complete rebuild | Dependent packages rebuilt from their stage
Boot loader preferred | U-Boot | Barebox
Systems | BusyBox init, OpenRC, systemd | systemd, BusyBox init
Boards ready to use | about 300 defconfigs | Those of DistroKit
Releases | Every 3 months, one LTS per year | Every month
Updates | Your choice | RAUC well integrated
Security list, SBOM | `make pkg-stats`, `make show-info`, CycloneDX | `fast-bsp-report`, `full-bsp-report`
Community, documents | Large | Small, active; mailing list in English
Commercial support | Several companies | Pengutronix

: Buildroot and PTXdist compared {#tbl-br-vs-ptx}

And Yocto? It has the largest number of layers from the manufacturers and the finest dependency tracking, at the price of complexity ([comparison with Buildroot](#sec-br-vs-yocto)).

**Choose Buildroot** for a quick start, a small system, a C library other than glibc, a board already in its list, or to learn. **Choose PTXdist** for an industrial product with several hardware variants, a long life, a strict control of each file, and Barebox and RAUC. **Choose Yocto** when the manufacturer delivers its BSP in this form or when several teams share packages.

::: exercises
1. Compare `package/libubootenv/libubootenv.mk` of Buildroot with `rules/libubootenv.make` of PTXdist. What does each one say that the other does not?
2. Build the `v8a` platform of DistroKit and start its image in QEMU. Compare its size and its start with those of lab 11.
:::
