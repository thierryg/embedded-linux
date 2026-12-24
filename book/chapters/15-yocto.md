# BitBake, OpenEmbedded, and Yocto {#ch-yocto}

[BitBake]{.idx} is a task engine written in Python, derived from Portage, the package tool of Gentoo. It reads recipes and executes their tasks in the right order and in parallel. **[OpenEmbedded]{.idx}** is the collection of recipes for
it. The **[Yocto Project]{.idx}**, created in 2010, develops both and publishes a tested reference, *Poky*, with documentation and long-term versions. It is the common base of the kits of most chip makers.

## Concepts {#sec-yocto-concepts}

![Layers, recipes, and results in Yocto](figures/ch15-yocto.pdf){#fig-yocto width=100%}

Term | Meaning
---|---
Recipe (`.bb`) | How to build one component
Append (`.bbappend`) | Changes that another layer adds to a recipe
Class (`.bbclass`) | Common code: `autotools`, `cmake`, `systemd`, `kernel`
[Layer]{.idx key="layer (Yocto)"} (`meta-…`) | A set of recipes: a chip maker, Qt, your product
Machine | The hardware: `conf/machine/*.conf`
Distro | General policies: C library, init, versions
Image | A recipe that lists the packages of a root file system
Shared state (sstate) | Cache of the results of tasks, identified by the hash of their inputs

: Yocto vocabulary {#tbl-yocto-terms}

Two characteristics explain the success of BitBake. First, a recipe contains *metadata* that can be conditional and inherited: the same recipe gives a different result for a machine, an architecture, or a distribution (`SRC_URI:append:mymachine = " file://fix.patch"`), without a copy. Second, BitBake knows nothing of Linux: it executes tasks. OpenEmbedded was thus also used to build for BSD systems and Cygwin.

## A build {#sec-yocto-build}

Since the 5.3 release the project proposes `bitbake-setup` to fetch the layers and create the configuration:

```
$ python3 -m venv bitbake-setup-venv && . bitbake-setup-venv/bin/activate
$ pip install bitbake-setup
$ bitbake-setup init                  # choose a release, a machine, a distro
$ . <directory printed by init>/build/init-build-env
$ bitbake core-image-minimal
$ runqemu nographic
```

The older method, still used by most vendors, clones each layer with git (often with the tool `repo` or `kas`), then sources `oe-init-build-env`. The first build needs about 100 GB of disk and several hours on a modest PC. Following
ones are fast thanks to the shared state. At the end of 2026 the supported series are 6.1, 6.0 (*wrynose*), and 5.0 (*scarthgap*); the last two have long-term support.

::: note
The commands of this chapter come from the documentation of the project. They were not executed for this book, unlike those of the Buildroot chapter.
:::

## A recipe {#sec-yocto-recipe}

```{.sh}
# recipes-apps/labd/labd_1.0.bb
SUMMARY = "Small status daemon"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=…"

SRC_URI = "git://git.example.com/labd.git;protocol=https;branch=main \
           file://labd.service"
SRCREV = "0123456789abcdef0123456789abcdef01234567"

inherit systemd useradd
SYSTEMD_SERVICE:${PN} = "labd.service"
USERADD_PACKAGES = "${PN}"
USERADD_PARAM:${PN} = "--system --no-create-home labd"

do_compile() {
    oe_runmake
}

do_install() {
    install -d ${D}${sbindir} ${D}${sysconfdir} ${D}${systemd_system_unitdir}
    install -m 0755 labd ${D}${sbindir}
    install -m 0644 labd.conf ${D}${sysconfdir}
    install -m 0644 ${UNPACKDIR}/labd.service ${D}${systemd_system_unitdir}
}
```

- `${D}` is the destination directory of the package, `${PN}` its name.
- BitBake executes the tasks in order: `do_fetch`, `do_unpack`, `do_patch`, `do_configure`, `do_compile`, `do_install`, `do_package`…
- Since 2021, *overrides* are written with a colon: `RDEPENDS:${PN}`. Old recipes with an underscore no longer work.

::: history
The course called the recipes "bbfiles" with the extension `.bbfile`; it is `.bb`. Its example installed the program with `install -m 0644`: the file would not have been executable. It also presented BitBake and Buildroot as similar tools at the
moment when Yocto was being created and changed the comparison completely.
:::

## Working on a component {#sec-yocto-devtool}

```
$ bitbake-layers create-layer ../meta-product && bitbake-layers add-layer ../meta-product
$ devtool modify labd               # extracts the source in workspace/sources
$ devtool build labd
$ devtool deploy-target labd root@192.168.1.101
$ devtool finish labd meta-product  # writes patches in the layer
$ bitbake -e labd | grep ^SRC_URI=  # the final value of a variable
$ bitbake -c cleansstate labd       # forget everything about this recipe
$ bitbake core-image-minimal -c populate_sdk
```

## Buildroot or Yocto? {#sec-br-vs-yocto}

Criterion | Buildroot | Yocto
---|---|---
Learning | Days | Weeks
First build | Less than one hour | Several hours, much disk space
Incremental build | Manual, sometimes a complete rebuild | Precise, shared between developers
Package manager on the target | No | Yes, if wanted (rpm, deb, ipk)
Several products and variants | One configuration each | Machines, distros, images combined
Vendor support | Some | Nearly all chip makers
Result | One image | Images, SDK, package repositories

: Buildroot and Yocto compared {#tbl-br-vs-yocto}

In practice: Buildroot for one product, a small team, and a system of a few dozen packages; Yocto for a family of products, several teams, or when the chip maker only delivers Yocto layers. Both are good tools; not using
one is the real mistake.

::: exercises
1. Translate `labinfo.mk` into a recipe with `inherit autotools`.
2. Look at the layers offered for a board you know. From which release do they date? Are they still updated?
:::
