# Board Support Packages {#ch-bsp}

A [BSP]{.idx key="BSP (board support package)"} (*board support package*) is all that is necessary to run a system on *one* board. The word designates very different deliveries: a directory of patches, a complete Yocto distribution, or a 10 GB archive with a virtual machine. This chapter explains what must be in it, how to judge one, how to make one, and how to maintain it.

## What a BSP contains {#sec-bsp-content}

![What depends on the board](figures/ch16-bsp.pdf){#fig-bsp width=100%}

Element | Specific to | Where
---|---|---
DRAM settings (timings, training) | Board | SPL of U-Boot, or a binary of the manufacturer
Clocks, power supplies (PMIC) | Board | SPL, device tree
Secure firmware: TF-A, OP-TEE | SoC | Their repositories, `plat/`
Boot loader | SoC + board | U-Boot: `configs/x_defconfig`, `board/`, device tree
Device tree | Board | `arch/arm64/boot/dts/<vendor>/`
Drivers | SoC, external chips | Mainline, or patches
Kernel configuration | Product | `defconfig` or fragments
Binary firmware: Wi-Fi, GPU, VPU, DDR | Chip | `linux-firmware`, or an archive with its own license
User-space libraries: GPU, codecs, camera | SoC | Often binary, tied to a C library and to a kernel version
Image layout, flashing tool | SoC + board | `genimage.cfg`, `wic`, `uuu`, `rkdeveloptool`
Documentation, licenses, tests | Board |

: Content of a BSP {#tbl-bsp-content}

The application, the services, and the C library are **not** part of the BSP. A clear boundary allows the hardware to be changed without touching the application, and the opposite.

## Three origins {#sec-bsp-origins}

Aspect | Manufacturer of the SoC | Mainline | Third party, community
---|---|---|---
Kernel | Its own branch, often an LTS with thousands of patches | kernel.org | Variable
Functions | Complete: GPU, video, camera, low power | What has been accepted | Between the two
Date of availability | With the chip | Months or years later | Variable
Security updates | Until the manufacturer loses interest | As long as Linux | Depends on people
Kernel upgrade | Painful | Easy | Variable
Support | Commercial | Mailing lists, companies | Forums

: Three kinds of BSP {#tbl-bsp-kinds}

The usual strategy: start with the BSP of the manufacturer, to validate the hardware; list what the *product* really uses; move to mainline as soon as all of this list is there.

## Where to find them {#sec-bsp-repos}

Manufacturer | Kernel, boot loader | Yocto layer
---|---|---
NXP i.MX | `github.com/nxp-imx/linux-imx`, `uboot-imx` | `github.com/nxp-imx/meta-imx`; community: `github.com/Freescale/meta-freescale`
TI Sitara | `git.ti.com`, `ti-linux-kernel` | `git.yoctoproject.org/meta-ti`
STM32MP | `github.com/STMicroelectronics/linux`, `u-boot` | `github.com/STMicroelectronics/meta-st-stm32mp`
Rockchip | `github.com/rockchip-linux` | `git.yoctoproject.org/meta-rockchip`
Raspberry Pi | `github.com/raspberrypi/linux`, `firmware` | `github.com/agherzan/meta-raspberrypi`
AMD (Xilinx) | `github.com/Xilinx/linux-xlnx`, `u-boot-xlnx` | `github.com/Xilinx/meta-xilinx`
Allwinner | Mainline, `linux-sunxi.org` | `github.com/linux-sunxi/meta-sunxi`
Microchip SAM | `github.com/linux4sam` | `github.com/linux4sam/meta-atmel`
Renesas | See the layer | `github.com/renesas-rcar/meta-renesas`
Qualcomm | Mainline and `git.codelinaro.org` | `github.com/qualcomm-linux/meta-qcom`
Arm reference platforms | Mainline | `git.yoctoproject.org/meta-arm`

: Repositories of common BSPs {#tbl-bsp-repos}

Mainline is itself the largest BSP: the arm64 directory of Linux 7.3.11 alone describes 1,599 boards, and U-Boot 2026.10 has more than 1,500 configurations. Search there first.

## Judging a BSP before buying the board {#sec-bsp-evaluate}

The BSP costs more than the chip during the life of a product. Ask for it *before* the choice of the hardware.

1. **Which kernel?** `git describe` in its tree. An LTS still maintained? The last commit?
2. **How far from mainline?**

   ```
   $ git log --oneline v6.12.40..vendor/branch | wc -l
   $ git diff --stat v6.12.40 vendor/branch | tail -1
   $ git diff --stat v6.12.40 vendor/branch -- drivers/ | sort -t'|' -k2 -nr | head
   ```

   A few dozen commits: easy to follow. Several thousand: you depend on the manufacturer for ever.
3. **Is there a history**, or a single commit "Initial import"? Without a history, security corrections cannot be followed.
4. **Which binaries?** For what C library, which kernel? With what right of redistribution?
5. **Can it be rebuilt** from an empty machine, without a network?
6. **Does the board start with mainline?** Test: `defconfig`, the device tree of the board, a BusyBox initramfs. One day of work, very instructive.
7. **Commitment**: until what date, in writing? In Europe, the Cyber Resilience Act requires security updates during the support period of the product.

## Making a BSP: bring-up {#sec-bsp-bringup}

The hardware team delivers a new board. An order that avoids looking for two faults at once:

```{.seq caption="Bring-up of a new board" #fig-bringup}
participants: Hardware, SPL, U-Boot, Linux, User space
Hardware: supplies, clocks, reset, boot mode pins
Hardware: JTAG connection, serial port at 3.3 V
Hardware -> SPL: first character on the UART
SPL: DRAM: settings, then a long memory test
SPL -> U-Boot: prompt: MMC, network, I2C
U-Boot -> Linux: earlycon, minimal device tree
Linux -> User space: initramfs, then the real disk
User space: one device at a time: test, commit
```

### 1. Start from the reference board {#sec-bsp-reference}

Your board copies the evaluation board of the manufacturer, with differences. Write these differences in a table: memory chip, PMIC, Ethernet PHY address, GPIOs. This is your list of work.

### 2. U-Boot {#sec-bsp-uboot}

```
configs/acme_gw1_defconfig                copied from the reference
arch/arm/dts/k3-am625-acme-gw1.dts        or the tree of Linux (OF_UPSTREAM)
board/acme/gw1/Kconfig, MAINTAINERS, gw1.c, gw1.env
```

The DRAM settings come from a spreadsheet or a tool of the manufacturer, and are validated by a test of several hours, hot and cold. An unstable memory later produces random errors that everybody will attribute to Linux.

### 3. The device tree of Linux {#sec-bsp-dts}

[]{.idx key="device tree!new board"}

```{.dts}
/dts-v1/;
#include "k3-am625.dtsi"                  /* the SoC: never modify it */

/ {
        model = "ACME GW1";
        compatible = "acme,gw1", "ti,am625";
        chosen { stdout-path = "serial2:115200n8"; };
};

&main_i2c0 {
        status = "okay";                  /* used on this board */
        clock-frequency = <400000>;

        temperature-sensor@48 {
                compatible = "ti,tmp102";
                reg = <0x48>;
        };
};
```

Begin with the console and the memory only. Add one device, test, commit. `make dtbs_check` compares the file with the official bindings.

### 4. The configuration {#sec-bsp-config}

Do not deliver a `.config` of 5,000 lines: nobody can review it. Take the `defconfig` of the architecture and add documented fragments, as in [lab 08](#lab-08).

### 5. Tests {#sec-bsp-tests}

Function | Test
---|---
Memory | `memtester`, `stressapptest`, 24 h, in the climatic chamber
Storage | `fio`; 1,000 power cuts
Network | `iperf3` in both directions, `ethtool -t`
Buses | `i2cdetect`, `spidev_test`, loopback of the serial ports
Consumption | Idle, load, suspend: 1,000 cycles with `rtcwake`
Restart | 1,000 warm and cold starts; count the failures
Watchdog | `echo c > /proc/sysrq-trigger`: does the board restart?

: Minimum tests of a BSP {#tbl-bsp-tests}

Automate them from the first day: `labgrid` (Pengutronix) or LAVA (Linaro) control the power, the serial port, and the network of real boards.

## Organizing the sources {#sec-bsp-layout}

The external tree of [lab 11](#lab-11) is a small BSP:

```
external/
├── configs/emblab_arm64_defconfig           versions, C library, packages
├── board/emblab/
│   ├── linux-arm64.defconfig                kernel configuration
│   ├── patches/linux/0001-mtd-cfi-….patch   one correction, explained
│   └── overlay/                             files added to the target
└── package/labd, package/labinfo            the application: another directory
```

The patch is a good example of what a BSP contains: the simulated flash of QEMU 10.0 interrupts a buffered write of a single word, so Linux could not save the U-Boot environment ([lab 19](#lab-19)). The correction concerns *this* board; it is in the BSP, with an explanation of the cause and the condition for its removal.

The same board in three systems, for example the BeaglePlay, supported by Buildroot and by DistroKit:

Element | Buildroot | Yocto | PTXdist
---|---|---|---
Board | `configs/beagleplay_defconfig` | `conf/machine/*.conf` in `meta-ti` | `platform-v8a/platformconfig`
Kernel | `BR2_LINUX_KERNEL_*` | `linux-ti-*.bb` | `kernelconfig`
Patches | `board/…/patches/` | `SRC_URI += "file://…"` | `patches/`
Files | `board/…/overlay` | `.bbappend` | `projectroot/`
Image | `genimage.cfg` | `.wks` (wic) | `image-beagleplay.make`

: Where the same information is stored {#tbl-bsp-layouts}

The Buildroot configuration of this board shows how many programs a recent SoC needs before Linux:

```
BR2_TARGET_TI_K3_R5_LOADER=y          # tiboot3.bin: SPL for the Cortex-R5
BR2_TARGET_ARM_TRUSTED_FIRMWARE=y     # BL31, secure monitor
BR2_TARGET_OPTEE_OS=y                 # secure system
BR2_TARGET_UBOOT=y                    # tispl.bin (SPL) and u-boot.img
BR2_LINUX_KERNEL_INTREE_DTS_NAME="ti/k3-am625-beagleplay"
```

## Maintaining it for ten years {#sec-bsp-maintenance}

- **Few patches, in order**, each with a clear message, its origin (`Upstream-Status:` or the address of the mailing list), and the condition for deleting it.
- **Send them to the projects.** An accepted patch is maintained by others. It is the only method that reduces the cost each year.
- **Follow an LTS kernel** and integrate each stable release: many small steps are safer than a jump of four years.
- **Archive everything**: sources, toolchain, build container, tools of the manufacturer. The directory `cache/` of this project is a miniature of it.
- **Watch the vulnerabilities**: `make pkg-stats` in Buildroot, `cve-check` in Yocto, and keep an SBOM for each version delivered.
- **Rebuild regularly** on an empty machine. A build that is not executed no longer works.
- **Licenses**: the GPL parts of the BSP must be provided with the product, including the scripts ([details](#ch-licenses)).

::: warning
Do not modify the SDK of the manufacturer directly. Put its original version in a branch, and yours in another. Without this, integrating its next version means finding your changes again by hand.
:::

::: exercises
1. For two boards of the same price, answer the seven questions of [section](#sec-bsp-evaluate).
2. Take a manufacturer's kernel and classify the commits of `drivers/`: already in mainline, specific, unnecessary for your product.
3. Create a second board in the external tree of lab 11, with 128 MB of RAM and without a network. What did you have to duplicate?
:::
