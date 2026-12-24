# The Device Tree {#ch-device-tree}

A PC describes itself: ACPI tables, PCI, and USB tell the kernel what is present. An embedded board does not. Until about 2011, each Arm board had a C file
in the kernel with the addresses of its devices. The [device tree]{.idx} replaced these files with **data**: a description of the hardware, compiled apart, that the boot
loader gives to the kernel. One kernel can then start on hundreds of boards.

This chapter explains what the device tree is for, how to write it, how it is produced and checked, what the kernel does with it, and how it is used in products.

## Role and purpose {#sec-dt-role}

### The problem {#sec-dt-problem}

[]{.idx key="device tree!purpose"}[]{.idx key="board file"}[]{.idx key="ACPI!and the device tree"}A temperature sensor on an I2C bus cannot announce itself. Reading a wrong address at random can block the bus or the processor. Somebody must tell the kernel: "there is a TMP75 on the second I2C
bus, at address 0x48; its alert line is GPIO 5; its supply is switched by GPIO 6". Three answers exist:

Method | Where the description is | A new board needs
---|---|---
Board file, before 2011 | C code in the kernel | A modified kernel
**Device tree** | A separate file of data | A new `.dtb` file, the same kernel
[ACPI]{.idx} | Tables and bytecode in the firmware | A new firmware

: Three ways to describe hardware that cannot be discovered {#tbl-dt-methods}

What the device tree brings:

- **One kernel for many boards.** The same arm64 `Image` starts on a Raspberry Pi, an i.MX 8, and the virtual machine of the labs. This is what allows a distribution such as Debian to support them.
- **Generic drivers.** The driver contains no address: it asks the tree. The driver `lm75` works on any bus of any board.
- **A separation of work.** The hardware team changes a resistor or a GPIO, the integrator changes a text file. No C code, no new validation of the driver.
- **A description that several programs share.** U-Boot, OP-TEE, Barebox, Linux, Xen, FreeBSD, and Zephyr read the same language.

### What it is not {#sec-dt-not}

The device tree describes what the hardware **is**, not what the software should do with it. "The LED is on GPIO 4" belongs to it; "the LED blinks when the network
works" does not, although a few historical properties cross this line. It contains no code, and it does not replace the driver: a node without a driver has no effect.

Devices that can be discovered (USB, most PCI cards) are normally absent. They appear only when something cannot be discovered: a supply, a reset line, a MAC address.

### The names {#sec-dt-names}

[]{.idx key="device tree!file names"}The same tree has several forms, and each has its own suffix:

Name | Meaning | Form
---|---|---
[DTS]{.idx} (`.dts`) | *Device tree source*: one board | Text
[DTSI]{.idx} (`.dtsi`) | *Include*: the chip, or a module common to several boards | Text
[DTB]{.idx} (`.dtb`) | *Device tree blob*: the compiled tree, given to the kernel | Binary
[FDT]{.idx} | *Flattened device tree*: the format of this binary file | Binary
[DTSO, DTBO]{.idx key="DTBO"} (`.dtso`, `.dtbo`) | [Overlay](#sec-dt-overlays): source and compiled forms | Text, binary
[dtc]{.idx} | *Device tree compiler* | Program
[Binding]{.idx key="device tree!binding"} (`.yaml`) | The rules for the nodes of one device | Text

: The names of the device tree {#tbl-dt-names}

::: note
**[DTD]{.idx}** is not one of them, although it is often written by mistake for DTB. A DTD is a *Document Type Definition*, the grammar of an XML or SGML document. The device tree
does have a grammar that says which properties are allowed: it is the binding, a YAML schema. The DTS is the document, the binding plays the role of the DTD, and the DTB is the compiled result.
:::

### A short history {#sec-dt-history}

[]{.idx key="device tree!history"}[]{.idx key="ePAPR"}The idea is older than embedded Linux:

Year | Event
---|---
1994 | [Open Firmware]{.idx} (IEEE 1275): Sun, Apple, and IBM machines describe themselves with a tree
2005 | Linux on PowerPC requires a tree, *flattened* in a file for boards without Open Firmware
2008 | ePAPR: a standard for embedded PowerPC
2011 | Arm adopts it, after Linus Torvalds complains about the quantity of board code
2012 | arm64 enters the kernel: device tree only, then ACPI for servers
2014 | Overlays in the kernel
2016 | The Devicetree Specification replaces ePAPR
2019 | The bindings become schemas that a program can check

: The device tree over time {#tbl-dt-history}

Linux 7.3.11 contains 3,691 `.dts`, 2,775 `.dtsi`, and 407 `.dtso` files, and more than 5,700 binding files. The files for arm64 are in `arch/arm64/boot/dts/<vendor>/`.

## Syntax {#sec-dt-syntax}

[]{.idx key="device tree!syntax"}[]{.idx key="device tree!complete example"}The examples of this chapter describe a small gateway. Its chip, the A100, is invented, but it is assembled from real blocks, so the official tools can check the files. The board completes the description of the chip:

```{.dts include="14-device-tree/gateway/acme-gateway.dts"}
```

- A **[node]{.idx key="device tree!node"}** has a name and, if it has a `reg` property, the address after `@` (the [unit address]{.idx}). The name says what the device does (`serial`, `rtc`, `temperature-sensor`), not its model.
- A **[property]{.idx key="device tree!property"}** has a name and a value.
- `label:` names a node; `&label` refers to it, here to complete a node defined in the `.dtsi`. The last value written wins.
- The order in the file is a matter of style, not of meaning.

### The values {#sec-dt-values}

[]{.idx key="device tree!types of values"}[]{.idx key="boolean property"}

Written | Type | Example
---|---|---
`"text"` | String; several strings separated by commas make a list | `compatible = "arm,pl061", "arm,primecell";`
`<1 0x20>` | [Cells]{.idx key="device tree!cell"}: unsigned 32-bit numbers | `reg = <0x48>;`
`[00 1a b6]` | Bytes, in hexadecimal | `local-mac-address = [02 00 00 00 00 01];`
nothing | Boolean: present means true | `gpio-controller;`
`<&label>` | [Phandle]{.idx}: the number of another node | `vs-supply = <&reg_sensor>;`
`&label` | The path of a node, as a string | `serial0 = &uart0;`
`/bits/ 8 <1 2>` | Numbers of another size | `/bits/ 64 <0x100000000>`

: Values of properties {#tbl-dt-values}

::: warning
A property that is present is **true**, even when it is written `my-option = <0>;`. To remove it, use `/delete-property/ my-option;`. `/delete-node/ &label;` removes a node.
:::

Everything is stored in big-endian order, whatever the processor. There are no variables, but the files of the kernel are first processed by the C preprocessor: hence `#include`, `#define`, and names such as
`GPIO_ACTIVE_LOW`, shared between the trees and the drivers in `include/dt-bindings/`.

### The file of the chip {#sec-dt-soc}

[]{.idx key="status (device tree)"}

```{.dts include="14-device-tree/gateway/acme-a100.dtsi"}
```

Normally the manufacturer writes this file. The nodes that need something outside the chip, a connector or a component, are `status = "disabled"`; the board enables those it uses with `"okay"`. A node without `status` is enabled.

### Addresses: reg, cells, and ranges {#sec-dt-addresses}

[]{.idx key="device tree!addresses"}[]{.idx key="reg (device tree)"}`reg` contains addresses and sizes, but not the number of cells of each. [`#address-cells`]{.idx key="#address-cells"} and [`#size-cells`]{.idx key="#size-cells"}, in the **parent**, give it:

Parent | `#address-cells` | `#size-cells` | `reg` of a child
---|---|---|---
Root, 64-bit | 2 | 2 | `<0x0 0x40000000 0x0 0x20000000>`: 512 MB at 0x40000000
`soc@10000000` | 1 | 1 | `<0x100000 0x1000>`: 4 KB
`i2c@120000` | 1 | 0 | `<0x48>`: an address on the bus, without a size
`cpus` | 1 | 0 | `<0>`: the number of the processor

: The same property under four parents {#tbl-dt-cells}

[`ranges`]{.idx key="ranges (device tree)"} translates the addresses of the children to those of the parent: `<child parent size>`. Here, `<0x0  0x0 0x10000000  0x10000000>` means "address 0 of the bus is address 0x10000000 of the
processor". The UART is therefore at 0x10000000 + 0x100000 = **0x10100000**, the address to give to `earlycon` and to look for in `/proc/iomem`. An empty `ranges;` means the same addresses; without `ranges`, as on I2C, the
processor cannot address the children directly.

### Referring to another device {#sec-dt-phandles}

[]{.idx key="device tree!interrupts"}[]{.idx key="device tree!GPIO"}[]{.idx key="device tree!clocks"}[]{.idx key="pinctrl"}A phandle is often followed by arguments. The *supplier* says how many, with a property `#…-cells`, and its binding says what they mean:

Consumer | Supplier declares | Arguments
---|---|---
`gpios = <&gpio0 4 GPIO_ACTIVE_LOW>` | `gpio-controller`, `#gpio-cells = <2>` | Line, polarity
`interrupts = <5 IRQ_TYPE_LEVEL_LOW>` | `interrupt-controller`, `#interrupt-cells = <2>` | Line, trigger
`interrupts = <GIC_SPI 1 IRQ_TYPE_LEVEL_HIGH>` | The same, `<3>` for the Arm GIC | Type, number, trigger
`clocks = <&clk24m>` | `#clock-cells = <0>` | None: a single output
`vs-supply = <&reg_sensor>` | A regulator | None
`pinctrl-0 = <&uart0_pins>` | The [pin controller]{.idx} | A group of pins
`dmas`, `resets`, `phys`, `power-domains` | `#dma-cells`, `#reset-cells`, … | Depends on the chip

: Links between devices {#tbl-dt-links}

The property `interrupts` does not name its controller: it is that of [`interrupt-parent`]{.idx}, in the node or in the nearest of its ancestors. Names such as `clock-names = "uartclk", "apb_pclk"` let the driver ask for a
resource by name instead of by position.

### Standard nodes {#sec-dt-standard-nodes}

Node | Content
---|---
[`/chosen`]{.idx key="/chosen"} | Not hardware: what the boot loader says to the kernel. `bootargs` (command line), `stdout-path` (console), `linux,initrd-start`
[`/aliases`]{.idx key="/aliases"} | Stable numbers: `serial0` becomes `ttyS0` or `ttyAMA0`, `mmc0` becomes `mmcblk0`
`/memory@…` | The RAM; often completed by the boot loader, which has measured it
[`/reserved-memory`]{.idx key="/reserved-memory"} | Areas kept for a video buffer, a coprocessor, or the last messages (`ramoops`)
`/cpus` | The cores, their caches, and how to start them
`/soc@…` | The internal bus of the chip, `simple-bus`: the kernel creates a device for each child
`/firmware`, `/psci` | Services of the secure firmware

: Nodes that every tree contains, or nearly {#tbl-dt-nodes}

## The property compatible {#sec-dt-compatible}

This is how a device finds its driver. [`compatible`]{.idx key="compatible (device tree)"} lists strings `"vendor,model"`, from the most specific to the most general. The kernel compares them with the table of each driver:

![From the node to the driver](figures/ch09-match.pdf){#fig-dt-match width=100%}

`"arm,pl061", "arm,primecell"` means: "this is a PL061; if you do not know it, treat it as a PrimeCell". The `compatible` of the root node identifies the board in the same way. Always write the exact component first, even when an older string is
enough today: the day an erratum is discovered, the driver will be able to recognize it, in products already sold.

### What the driver sees {#sec-dt-driver}

[]{.idx key="device tree!and drivers"}In the driver, the tree is reduced to requests for resources. The complete example is in [chapter 28](#sec-platform-driver).

In the tree | In the driver
---|---
`compatible = "lab,blinker"` | `struct of_device_id` table, `MODULE_DEVICE_TABLE(of, …)`
`reg` | `devm_platform_ioremap_resource()`
`interrupts` | `platform_get_irq()`
`out-gpios` | `devm_gpiod_get(dev, "out", …)`
`clocks`, `clock-names` | `devm_clk_get_enabled(dev, "apb_pclk")`
`vs-supply` | `devm_regulator_get_enable(dev, "vs")`
`period-ms = <200>` | `device_property_read_u32(dev, "period-ms", &v)`
A boolean | `device_property_read_bool()`

: From properties to functions {#tbl-dt-api}

The `device_property_…()` functions also work with ACPI; the older `of_property_…()` functions work only with the device tree.

### Bindings {#sec-dt-bindings}

The strings and the properties that a driver accepts are its **binding**, documented in `Documentation/devicetree/bindings/` as YAML files. Read it *before* writing a node: it is the only reference. The binding of the device of [lab 14](#lab-14) is:

```{.yaml include="14-device-tree/gateway/bindings/misc/lab,blinker.yaml"}
```

A binding is a contract. A product may receive a new kernel with an old tree, so a published property is never renamed, and a new property is optional. Properties specific to one manufacturer carry its prefix: `ti,alert-polarity-active-high`. Units are in
the name: `-ms`, `-microvolt`, `-ohms`.

## Generating the tree {#sec-dt-generation}

![From the sources to the kernel](figures/ch09-flow.pdf){#fig-dt-flow width=100%}

### Where the source comes from {#sec-dt-origin}

[]{.idx key="device tree!generation"}[]{.idx key="STM32CubeMX"}[]{.idx key="FPGA!device tree"}[]{.idx key="LiteX"}Nobody starts from an empty file. In order of preference:

1. **The kernel.** Look for a board with the same chip in `arch/*/boot/dts/`, copy its `.dts`, keep the `.dtsi`. This is the usual method, described in [chapter 23](#sec-bsp-dts).
2. **The manufacturer.** The kernel of its [BSP](#ch-bsp) contains the tree of the evaluation board. Its properties may not exist in the official kernel.
3. **A tool that knows the chip.** STM32CubeMX (STMicroelectronics) and the configuration tools of NXP and TI write at least the nodes of the pins, from a graphical choice.
4. **A generator, for FPGAs.** The hardware is different in each project: the tree is produced from the design. AMD provides `device-tree-xlnx` and its successor for Vivado, LiteX provides `litex_json2dts_linux`.
5. **The running machine.** QEMU writes its own (`-M virt,dumpdtb=file`), and a board gives back the tree that it uses:

```
# dtc -I fs -O dts -o running.dts /proc/device-tree
```

A decompiled tree is useful to understand, not to maintain: labels, comments, and names of constants are lost.

### Compiling {#sec-dt-compile}

[]{.idx key="device tree!compilation"}[]{.idx key="device tree!decompilation"}

```
$ dtc -I dts -O dtb -o board.dtb board.dts        # compile
$ dtc -I dtb -O dts board.dtb                     # decompile
```

This is enough for a file without `#include`. For the others, the C preprocessor must run first. The kernel does everything:

```
$ make ARCH=arm64 dtbs                            # all those of the configuration
$ make ARCH=arm64 ti/k3-am625-beagleplay.dtb      # only one
$ make ARCH=arm64 dtbs_install INSTALL_DTBS_PATH=/srv/tftp/dtbs
```

To add a board, put its file in the directory of the vendor and add a line to the `Makefile` of this directory:

```
dtb-$(CONFIG_ARCH_K3) += k3-am625-acme-gw1.dtb
DTC_FLAGS_k3-am625-acme-gw1 += -@                 # keep the labels, for overlays
```

The script of the example does the same work without the kernel, and merges and checks the result:

```{.sh include="14-device-tree/gateway/build.sh"}
```

### In the build systems {#sec-dt-build-systems}

[]{.idx key="Buildroot!device tree"}[]{.idx key="Yocto!device tree"}[]{.idx key="U-Boot!device tree"}

System | A tree of the kernel | Your own | Labels kept (`-@`)
---|---|---|---
[Buildroot](#ch-buildroot) | `BR2_LINUX_KERNEL_INTREE_DTS_NAME` | `BR2_LINUX_KERNEL_CUSTOM_DTS_DIR` | `BR2_LINUX_KERNEL_DTB_OVERLAY_SUPPORT`
[Yocto](#ch-yocto) | `KERNEL_DEVICETREE` | A patch in a `.bbappend`, or the class `devicetree` | `KERNEL_DTC_FLAGS = "-@"`
U-Boot | `CONFIG_DEFAULT_DEVICE_TREE`, `CONFIG_OF_UPSTREAM` | `arch/arm/dts/`, additions in `*-u-boot.dtsi` | `CONFIG_OF_LIBFDT_OVERLAY` to apply them

: The device tree in the build systems {#tbl-dt-build-systems}

Since Linux 6.12, Buildroot replaces `BR2_LINUX_KERNEL_CUSTOM_DTS_PATH` by `…_DTS_DIR`: a directory with the same vendor subdirectories as the kernel.

### Checking {#sec-dt-check}

[]{.idx key="device tree!validation"}[]{.idx key="dtschema"}[]{.idx key="dtbs_check"}`dtc` checks the syntax and a few conventions. It does not know the devices. [`dt-validate`]{.idx key="dt-validate"}, from the `dtschema` project, compares each node with its binding:

```
$ pip install dtschema
$ make ARCH=arm64 CHECK_DTBS=y ti/k3-am625-beagleplay.dtb     # one board
$ make ARCH=arm64 dtbs_check                                  # all of them
$ make dt_binding_check DT_SCHEMA_FILES=lab,blinker.yaml      # a new binding
```

We made four mistakes in the gateway on purpose:

Mistake | Message
---|---
Wrong label: `&uart9` | `dtc`: `Label or path uart9 not found` (error)
`@48` with `reg = <0x49>` | `dtc`: `I2C bus unit address format error, expected "49"` (warning)
`clock-frequency = "fast"` | `dt-validate`: `b'fast\x00' is not one of [100000, 400000, …]`
`interrupts` on a `national,lm75` | `dt-validate`: `False schema does not allow [[5, 8]]`

: Who finds which mistake {#tbl-dt-mistakes}

The last one is instructive: the LM75 of National is not in the list of the chips whose alert line may be described, and the TMP75 is. `dtc` accepts the file without a word. `False schema` means "this property is forbidden here".

No tool can find a wrong GPIO number or a wrong voltage: these errors are correct sentences that describe another board. Only the schematic tells the truth.

### Inside the blob {#sec-dt-format}

[]{.idx key="device tree!binary format"}`hexdump -C` of a tree with a `model` and one node `led` (131 bytes):

```
00000000  d0 0d fe ed 00 00 00 83  00 00 00 38 00 00 00 78  magic, total size, offsets
00000010  00 00 00 28 00 00 00 11  00 00 00 10 00 00 00 00  version 17, compatible with 16
00000020  00 00 00 0b 00 00 00 40  00 00 00 00 00 00 00 00  sizes; reserved areas: none
00000030  00 00 00 00 00 00 00 00  00 00 00 01 00 00 00 00  1 = start of a node, name ""
00000040  00 00 00 03 00 00 00 05  00 00 00 00 74 69 6e 79  3 = property, 5 bytes, "tiny"
00000050  00 00 00 00 00 00 00 01  6c 65 64 00 00 00 00 03  1 = start of the node "led"
00000060  00 00 00 04 00 00 00 06  00 00 00 04 00 00 00 02  value 4; 2 = end of the node
00000070  00 00 00 02 00 00 00 09  6d 6f 64 65 6c 00 67 70  9 = end; names "model", "gpio"
00000080  69 6f 00
```

The file starts with the number [`0xd00dfeed`]{.idx key="0xd00dfeed"}, useful to recognize it in a flash dump. The names of the properties are stored once, in a separate block. The whole gateway takes about 3 KB, a real board 50 to 100 KB. The library
[libfdt]{.idx} reads and modifies this format in place, without allocating memory: it is used by U-Boot, the kernel, and QEMU.

## From the boot loader to the driver {#sec-dt-boot}

[]{.idx key="device tree!during the boot"}[]{.idx key="deferred probe"}[]{.idx key="fixup (device tree)"}

```{.seq caption="The device tree during the boot" #fig-dt-boot}
participants: Flash, U-Boot, Linux, Driver
Flash -> U-Boot: board.dtb, and overlays
U-Boot: apply the overlays
U-Boot: add memory size, MAC addresses, bootargs
U-Boot -> Linux: address of the tree in a register
Linux: early: memory, command line, console
Linux: unflatten: a tree of struct device_node
Linux: create the devices of the simple-bus
Linux -> Driver: compatible matches: probe()
Driver -> Linux: GPIO, clock, supply, interrupt
```

**The boot loader** chooses the file, loads it, and completes it: what is written in the flash is not exactly what the kernel receives. U-Boot fills `/memory`, `/chosen/bootargs`, and the MAC address of the interfaces
that have an alias `ethernet0`, `ethernet1`.

Architecture | Register with the address of the tree
---|---
arm64 | `x0`; aligned on 8 bytes, 2 MB at most
Arm, 32-bit | `r2` (`r0` = 0)
RISC-V | `a1` (`a0` = number of the hart)

: How the kernel receives the tree {#tbl-dt-registers}

For an old boot loader that knows nothing of the device tree, `CONFIG_ARM_APPENDED_DTB` (32-bit Arm) lets the kernel use a tree glued to the end of the `zImage`: `cat zImage board.dtb > zImage-dtb`.

**The kernel** reads the memory and the command line from the blob, very early, then builds a tree of `struct device_node`. It creates a [platform device]{.idx} for each child of a `simple-bus`. The children of an I2C or SPI bus are created later, by
the driver of the controller. If the GPIO or the supply of a device is not ready, `probe()` returns `-EPROBE_DEFER` and the kernel tries again later: the order of the nodes has no importance. The kernel also reads the links between nodes
(*[fw_devlink]{.idx}*) to start the suppliers first.

::: note
**U-Boot has its own tree**, the *control* device tree, to find its drivers. It may be different from the tree of Linux, and it can hold the public key of [verified boot](#sec-verified-boot).
`fdt addr ${fdtcontroladdr}` selects it.
:::

## Overlays {#sec-dt-overlays}

[]{.idx key="fdtoverlay"}[]{.idx key="symbols (device tree)"}An [overlay]{.idx key="device tree!overlay"} (`.dtbo`) is a fragment added to a compiled tree: an expansion board, a screen, a variant. This one adds a clock card to the gateway:

```{.dts include="14-device-tree/gateway/acme-clock-card.dtso"}
```

The overlay refers to nodes of the base by their *labels*. Labels normally disappear at compilation: the base must be compiled with `dtc -@`, which keeps them in a node `/__symbols__`. Without it, `fdtoverlay` 1.6 answers `FDT_ERR_NOTFOUND`; version 1.7 answers `FDT_ERR_BADOFFSET` and names the missing node. The overlay itself keeps
the names to resolve in `__fixups__`. A target can also be a path, `&{/soc@10000000/i2c@120000}`, which needs no label but depends on one precise tree.

Who applies it | How
---|---
The host, during the build | `fdtoverlay -i base.dtb -o final.dtb card.dtbo`; in the kernel, `final-dtbs := base.dtb card.dtbo`
U-Boot, by commands | `fdt addr ${fdt_addr_r}`, `fdt resize 8192`, `fdt apply ${overlay_addr}`
U-Boot, menu | `fdtoverlays /card.dtbo` in `extlinux.conf`
U-Boot, FIT image | A configuration with `fdt = "base", "card";`
Firmware of the Raspberry Pi | `dtoverlay=` and `dtparam=` in `config.txt`
Android boot loader | Partition `dtbo`
Linux, while running | `of_overlay_fdt_apply()`, from a driver only

: Where an overlay can be applied {#tbl-dt-overlays}

::: warning
The official kernel has **no interface to apply an overlay from user space**. The directory `/sys/kernel/config/device-tree/overlays` exists only in the kernels of some manufacturers. Removing nodes while drivers use them is not safe. In a product, apply overlays in the boot
loader. If `fdt apply` fails, U-Boot declares the base tree invalid too: load it again before continuing.
:::

[Lab 14](#lab-14) starts from the tree generated by QEMU, which has no label; it adds one, then recompiles:

```{.dts include="14-device-tree/lab-overlay.dts"}
```

```{.sh include="14-device-tree/build-dtb.sh"}
```

::: warning
The tree must describe the machine that really runs. In [lab 10](#lab-10), we first extracted the tree of the QEMU machine without the option `-bios`. With a
firmware, QEMU does not create the PL061 GPIO controller; the kernel, told that it existed, read an address where nothing answers, and stopped in `amba_read_periphid()`
before the console worked. Only `earlycon` made the cause visible.
:::

## Common uses {#sec-dt-usual}

[]{.idx key="device tree!common uses"}[]{.idx key="Raspberry Pi!device tree"}[]{.idx key="Android!device tree"}The device tree is present in more places than embedded boards:

- **Single-board computers.** On a Raspberry Pi, `dtparam=i2c_arm=on` or `dtoverlay=disable-bt` in `config.txt` modify the tree before Linux starts. A distribution installs one kernel and hundreds of `.dtb` files; the boot loader chooses.
- **Virtual machines.** QEMU describes the machine `virt` to the guest, and Xen starts guests without a control domain (*dom0less*) from descriptions in the tree.
- **Phones.** Android separates the tree of the chip, common to a family, from the overlay of the model, in the partition `dtbo`.
- **Other systems.** FreeBSD, U-Boot, Barebox, and OP-TEE read the same files.
- **Microcontrollers.** [Zephyr]{.idx} uses the same syntax, but **at compilation**: the tree becomes C macros, and nothing remains in the flash. The syntax is shared, the bindings are not always.
- **PCs and Arm servers** use ACPI. Linux on x86 can read a device tree, but almost no machine provides one.

## In embedded products {#sec-dt-embedded}

### Starting a new board {#sec-dt-bringup}

[]{.idx key="device tree!new board"}Work in small steps, each one tested and committed:

1. Include the `.dtsi` of the chip; write `model`, `compatible`, `memory`, and `chosen` with the console. Start with `earlycon`.
2. Supplies and pins, from the schematic. Most "driver" problems of a new board are here.
3. The storage of the root file system, then the network.
4. The I2C, SPI, and GPIO devices, one at a time.
5. Watchdog, suspend, temperatures; then disable what is not connected.

### One product, several variants {#sec-dt-variants}

[]{.idx key="device tree!variants of a product"}[]{.idx key="HAT"}

Method | Suitable for
---|---
One `.dts` per variant, common parts in a `.dtsi` | A few variants known in advance. The simplest to test
Base + overlays | Optional cards that can be combined
Corrections by the boot loader | A value: memory size, MAC address, serial number

: Managing the variants of a product {#tbl-dt-variants}

The boot loader must recognize the hardware: resistors on GPIO or ADC lines, or an EEPROM on each card with its identifier and revision, as on the BeagleBone and the HATs of the Raspberry Pi. A [FIT image](#ch-uboot) groups the kernel and all
the trees, and U-Boot chooses the configuration:

```
=> if test "${board_rev}" = "2"; then setenv conf conf-rev2; else setenv conf conf-rev1; fi
=> bootm ${kernel_addr_r}#${conf}
```

### Typical needs {#sec-dt-needs}

[]{.idx key="ramoops"}[]{.idx key="fixed-partitions"}[]{.idx key="remoteproc"}[]{.idx key="nvmem"}

Need | In the tree
---|---
Keep the last messages after a crash | `ramoops` in `/reserved-memory`, as in the example
Divide a raw flash | `partitions { compatible = "fixed-partitions"; … }`, `read-only` for the boot loader
Protocol on an RS-485 line | `linux,rs485-enabled-at-boot-time`, `rs485-rts-delay`
Memory for a DSP or a Cortex-M | `/reserved-memory` with `no-map`, and a `remoteproc` node
Read the MAC address in an EEPROM | `nvmem-cells = <&mac>`, `nvmem-cell-names = "mac-address"`
Stable names for the disks | `mmc0`, `mmc1` in `/aliases`
Power button that wakes the system | `gpio-keys` with `wakeup-source`
A component driven from user space | `spidev`, with the name of the real component
Blocks of an FPGA | An overlay applied with the bitstream, by the *FPGA region* driver

: What an embedded project often writes {#tbl-dt-needs}

Unused devices should be `disabled`: the boot is shorter, the consumption lower, and there are fewer drivers to attack.

### Security and maintenance {#sec-dt-security}

[]{.idx key="device tree!security"}[]{.idx key="device tree!update"}

- **The tree is part of the chain of trust.** Whoever changes it can change the command line (`init=/bin/sh`), enable a debug port, or give a driver the address of protected memory. Sign it with the kernel in the FIT image. Sign the overlays too.
- **Update it with the kernel**, in the same A/B slot. A new kernel must accept an old tree, but a tree *newer* than the kernel is not guaranteed to work.
- **Keep the modifications outside the `.dtsi`** of the manufacturer: a new version will then replace it without a conflict.
- **Submit the board to the official kernel** if you can. Its tree will be corrected with the drivers.
- **Check it in continuous integration**: `dtbs_check`, and a comparison of the compiled trees after each change with `scripts/dtc/dtx_diff old.dtb new.dtb`.

## Diagnosis {#sec-dt-tools}

[]{.idx key="device tree!diagnosis"}[]{.idx key="fdtget"}[]{.idx key="fdtput"}[]{.idx key="dtx_diff"}

```
# tr '\0' '\n' < /proc/device-tree/model           # which tree is this?
# ls /proc/device-tree/                           # the tree of the running system
# dtc -I fs -O dts /proc/device-tree | less       # as text
$ fdtget board.dtb /chosen stdout-path            # read one property
$ fdtput -t s board.dtb /soc/i2c@120000 status okay   # change one, for a test
$ scripts/dtc/dtx_diff old.dtb new.dtb            # compare two trees
=> fdt addr ${fdt_addr_r}; fdt print /chosen      # in U-Boot
```

When a device does not work, follow the chain:

1. Is the node present in `/proc/device-tree`, with `status = "okay"`? The boot loader may have loaded another file.
2. Is there a device in `/sys/bus/platform/devices/` (or `i2c`, `spi`)?
3. Does it have a link `driver`? If not: driver not configured, or `compatible` misspelled.
4. Did the initialization fail? `dmesg`, and `/sys/kernel/debug/devices_deferred` for the devices that wait for another one (a clock, a regulator, a GPIO).

Symptom | Frequent cause
---|---
Nothing after `Starting kernel ...` | Wrong tree, overwritten tree (addresses too close), or wrong `stdout-path`
The change has no effect | Old `.dtb`: in the FIT image, in another partition, or in the TFTP directory
Device absent, no message | `status = "disabled"`, in the node or in one of its parents
Waits forever in `devices_deferred` | Driver of the supplier (regulator, clock) not configured
I2C device does not answer | Supply off, or address written on 8 bits (0x90) instead of 7 (0x48)
Interrupt continuously, or never | Wrong trigger or polarity
`FDT_ERR_NOTFOUND` or `FDT_ERR_BADOFFSET` with an overlay | Base compiled without `-@`, or label absent
`FDT_ERR_NOSPACE` in U-Boot | `fdt resize` forgotten

: Symptoms and causes {#tbl-dt-symptoms}

## Lexicon {#sec-dt-lexicon}

[]{.idx key="device tree!lexicon"}Alias
:   Short name of a node in `/aliases`. It gives a stable number to a device.

Base tree
:   Compiled tree of the board, before the overlays.

Binding
:   Contract between a tree and a driver: accepted strings and properties. A YAML file, which plays the role of a grammar.

Blob
:   Binary file. DTB: *device tree blob*.

Cell
:   Unsigned 32-bit number, big-endian, between `<` and `>`.

Compatible
:   Property that identifies a device, and selects its driver.

Control device tree
:   Tree that U-Boot uses for itself.

Deferred probe
:   Initialization postponed because a supplier is not ready.

DTB, DTBO
:   Compiled tree, compiled overlay.

dtc
:   Compiler and decompiler of device trees.

DTD
:   *Document Type Definition*, the grammar of an XML document. Not a term of the device tree.

DTS, DTSI, DTSO
:   Sources: board, included file, overlay.

dtschema
:   Python project that contains `dt-validate` and the general rules.

FDT
:   *Flattened device tree*: the binary format, with everything in one block of memory.

Fixup
:   (1) Correction of the tree by the boot loader. (2) In an overlay, reference to complete when it is applied.

Label
:   Name given to a node in the source, used with `&`. Lost at compilation, except with `-@`.

libfdt
:   C library that reads and modifies an FDT.

Live tree
:   Tree in the memory of the kernel, visible in `/proc/device-tree`.

Node
:   Element of the tree: a device, a bus, or a group.

Open Firmware
:   Standard of 1994 (IEEE 1275), the origin of the device tree. Hence the prefix `of_` in the kernel.

Overlay
:   Fragment that completes or modifies a compiled tree.

Phandle
:   Number that identifies a node, so that another node can refer to it.

Property
:   Name and value inside a node.

Specifier
:   Cells that follow a phandle: line, polarity, channel.

Symbols
:   Node `/__symbols__`: the labels and their paths, kept for the overlays.

Unit address
:   Part of the name of a node after `@`; the same number as the first address of `reg`.

## Bibliography and links {#sec-dt-links}

[]{.idx key="device tree!bibliography and links"}**To read first**: the presentation of Thomas Petazzoni [@petazzoni2014], then the page *Linux and the Devicetree* of the kernel documentation. **The reference** is the Devicetree Specification [@dtspec], version 0.4.
**For the origin and the reasons**: Likely and Boyer [@likely2008], who brought it to embedded boards, IEEE 1275 [@ieee1275], and the critical view of Neil Brown [@brown2013]. **On overlays**: Corbet [@corbet2014]. **On drivers**: Madieu [@madieu2022] and Simmonds [@simmonds2021].
The complete references are in the bibliography at the end of the book.

Specification and tools | Address
---|---
Devicetree project | <https://www.devicetree.org/>
Versions of the specification | <https://github.com/devicetree-org/devicetree-specification/releases>
`dtc`, `libfdt` | <https://git.kernel.org/pub/scm/utils/dtc/dtc.git>
`dtschema`, `dt-validate` | <https://github.com/devicetree-org/dt-schema>
Trees and bindings without the kernel | <https://git.kernel.org/pub/scm/linux/kernel/git/devicetree/devicetree-rebasing.git/>

: Links: specification and tools {#tbl-dt-links-spec}

Linux | Address
---|---
Linux and the Devicetree | <https://docs.kernel.org/devicetree/usage-model.html>
Writing a binding: advice | <https://docs.kernel.org/devicetree/bindings/writing-bindings.html>
Writing a binding: the schema | <https://docs.kernel.org/devicetree/bindings/writing-schema.html>
Coding style | <https://docs.kernel.org/devicetree/bindings/dts-coding-style.html>
Overlays | <https://docs.kernel.org/devicetree/overlay-notes.html>
Functions for drivers | <https://docs.kernel.org/devicetree/kernel-api.html>
Boot protocol of arm64 | <https://docs.kernel.org/arch/arm64/booting.html>
Browse the bindings | <https://elixir.bootlin.com/linux/latest/source/Documentation/devicetree/bindings>
Mailing list | <https://lore.kernel.org/devicetree/>

: Links: Linux {#tbl-dt-links-linux}

Boot loaders, products, tutorials | Address
---|---
U-Boot: control device tree | <https://docs.u-boot.org/en/latest/develop/devicetree/control.html>
U-Boot: overlays | <https://docs.u-boot.org/en/latest/usage/fdt_overlays.html>
U-Boot: command `fdt` | <https://docs.u-boot.org/en/latest/usage/cmd/fdt.html>
Raspberry Pi: list of the overlays | <https://github.com/raspberrypi/linux/blob/rpi-6.12.y/arch/arm/boot/dts/overlays/README>
Android: overlays | <https://source.android.com/docs/core/architecture/dto>
Zephyr | <https://docs.zephyrproject.org/latest/build/dts/index.html>
AMD: generator for FPGAs | <https://github.com/Xilinx/system-device-tree-xlnx>
Tutorial | <https://elinux.org/Device_Tree_Usage>
Collection of articles and talks | <https://elinux.org/Device_Tree_Reference>
Difficult points explained | <https://elinux.org/Device_Tree_Mysteries>

: Links: boot loaders, products, and tutorials {#tbl-dt-links-products}

All addresses were checked in December 2026. The terms of this chapter are in the index at the end of the book, under their own name or under *device tree*.

::: exercises
1. Decompile the tree of the `virt` machine. How many `virtio_mmio` nodes are there? Why does only one or two of them correspond to a device?
2. Add a second LED to the overlay, with the trigger `timer`. Change its period from `/sys/class/leds`.
3. Introduce an error in the string `gpio-leds`. At which step of the diagnosis do you see it?
4. In the gateway, compute the address of the watchdog as seen by the processor. Verify with the property `ranges`.
5. Reproduce the four mistakes of the section [Checking](#sec-dt-check) in the gateway and run `build.sh`. Which ones stop the script?
6. Write an overlay that adds a TMP75 at address 0x49 on the I2C bus of the gateway, then merge the two overlays.
:::
