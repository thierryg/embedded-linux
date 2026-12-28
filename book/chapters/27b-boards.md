# Four Boards, From the SD Card to the Prompt {#ch-boards}

The labs of this book run in QEMU. This chapter gives what changes with real hardware, for four boards at a reasonable price, with the complete commands. The method is the same for any board: console, boot loader, network, kernel, root file system over the network, and only then the storage.

::: warning
The commands of this chapter come from the laboratory guides of Bootlin and from the documentation of U-Boot. They were read and corrected, but **not executed on the boards** for this book. Versions are those of the guides, except where the text says otherwise.
:::

## The boards {#sec-four-boards}

Board | BeagleBone Black | STM32MP157-DK1 | BeaglePlay | FRDM i.MX93
---|---|---|---|---
SoC | AM3358, 1 × A8 | STM32MP157, 2 × A7 + M4 | AM625, 4 × A53 + R5, M4 | i.MX93, 2 × A55 + M33
Architecture | ARMv7, 32 bits | ARMv7, 32 bits | ARMv8, 64 bits | ARMv8, 64 bits
Console on the PC | USB adapter, `/dev/ttyUSB0` | ST-LINK, CN11, `/dev/ttyACM0` | USB adapter | Debug USB-C, `/dev/ttyACM0`
Console in Linux | `ttyS0` | `ttySTM0` | `ttyS2` | `ttyLP0`
Boot from SD | Hold S2 at power-up | Boot switches | Hold USR at power-up | Switches 1-2 on, 3-4 off (`1100`)
U-Boot configuration | `am335x_evm` | `stm32mp15` | `am62x_beagleplay_r5` and `_a53` | `imx93_frdm`
Kernel device tree | `ti/omap/am335x-boneblack` | `st/stm32mp157a-dk1` | `ti/k3-am625-beagleplay` | `freescale/imx93-11x11-frdm`
Kernel, DTB addresses | `0x81000000`, `0x82000000` | `0xc2000000`, `0xc4000000` | `0x80000000`, `0x82000000` | `0x80400000`, `0x83000000`
Boot command | `bootz` | `bootz` | `booti` | `booti`
Network for the labs | USB gadget | Ethernet | Ethernet | Ethernet

: Four boards {#tbl-four-boards}

All the consoles work at 115200 bauds, 8 bits, no parity. A toolchain for each: `arm-linux-gnueabihf` for the first two, `aarch64-linux-gnu` for the others, plus a 32-bit bare-metal or Linux ARM compiler for the R5 of the BeaglePlay. If you build your own with crosstool-NG, the version of the kernel headers must be **equal to or older than** the kernel that will run on the board ([section](#sec-kernel-headers)).

## The console {#sec-board-console}

```
$ ls -l /dev/ttyUSB* /dev/ttyACM*
$ sudo adduser $USER dialout              # then open a new session
$ picocom -b 115200 /dev/ttyUSB0          # quit: Ctrl-a Ctrl-x
```

On a 3-wire adapter, connect the TX of the cable to the RX of the board and the reverse, and the ground. Check the voltage: **3.3 V**; a 5 V or RS-232 level destroys the input. Do not connect the power wire. On the BeagleBone Black, the pin next to the power connector is the ground, pin 4 is the RX of the board and pin 5 its TX.

A silent console has few causes, to be examined in this order: exchanged wires, wrong speed (characters appear, but unreadable), the board waiting for a boot medium, the wrong port (`ttyS2` on the BeaglePlay, not `ttyS0`), a `console=` parameter that does not correspond: U-Boot is displayed and the kernel is not. In this last case, `earlycon` without a value uses `stdout-path` from the device tree and shows the first messages.

## Preparing the SD card {#sec-board-sdcard}

::: warning
`dd` and `parted` destroy without asking. Identify the card with `lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS` before *and* after its insertion, and unmount its partitions. In these examples it is `/dev/mmcblk0`; on a laptop, `/dev/nvme0n1` or `/dev/sda` is your system.
:::

### BeagleBone Black

```
$ git clone https://source.denx.de/u-boot/u-boot.git && cd u-boot && git checkout v2026.10
$ export CROSS_COMPILE=arm-linux-gnueabihf-
$ make am335x_evm_defconfig
$ make -j$(nproc) DEVICE_TREE=ti/omap/am335x-boneblack      # MLO and u-boot.img
$ sudo sfdisk /dev/mmcblk0 <<EOF
label: dos
start=1MiB, size=64MiB, type=c, bootable
EOF
$ sudo mkfs.vfat -a -F 32 -n boot /dev/mmcblk0p1
```

Copy `MLO` and `u-boot.img` into the partition. The option `-a` disables the alignment of the structures: recent versions of `mkfs.vfat` align them in a way that the ROM of the AM335x does not understand. Hold S2 (near the USB host connector) while the power arrives; the choice then lasts until the next power cut, not only until the next reset. The guide uses U-Boot 2024.04; its device tree name is then `am335x-boneblack`, without a directory.

::: note
Since 2024, U-Boot takes most of its device trees from a copy of the kernel sources (`dts/upstream`, option `CONFIG_OF_UPSTREAM`). The names have the same form as in the kernel: `vendor/file`. When a build complains about a missing device tree, look first in `dts/upstream/src/`.
:::

### STM32MP157-DK1

TF-A must be built after U-Boot, because the FIP contains it:

```
$ cd u-boot && make stm32mp15_defconfig && make -j$(nproc) DEVICE_TREE=st/stm32mp157a-dk1
$ cd ../trusted-firmware-a && git checkout v2.14.0
$ make ARM_ARCH_MAJOR=7 ARCH=aarch32 PLAT=stm32mp1 AARCH32_SP=sp_min \
       DTB_FILE_NAME=stm32mp157a-dk1.dtb STM32MP_SDMMC=1 \
       BL33=../u-boot/u-boot-nodtb.bin BL33_CFG=../u-boot/u-boot.dtb fip all
```

The partitions are recognized **by their names**:

```
$ sudo parted --script /dev/mmcblk0 mklabel gpt \
       mkpart fsbl1 2048s 4095s   mkpart fsbl2 4096s 6143s \
       mkpart fip 6144s 10239s    mkpart bootfs 10240s 131071s
$ out=build/stm32mp1/release
$ sudo dd if=$out/tf-a-stm32mp157a-dk1.stm32 of=/dev/mmcblk0p1 bs=1M conv=fdatasync
$ sudo dd if=$out/tf-a-stm32mp157a-dk1.stm32 of=/dev/mmcblk0p2 bs=1M conv=fdatasync
$ sudo dd if=$out/fip.bin of=/dev/mmcblk0p3 bs=1M conv=fdatasync
$ sudo mkfs.ext4 -L boot -O ^metadata_csum /dev/mmcblk0p4
```

The configuration `stm32mp15` corresponds to a boot through TF-A; `stm32mp15_basic` makes an SPL which replaces it. Here BL32 is the minimal monitor; ST now recommends OP-TEE instead (`AARCH32_SP=optee`, with the three files of OP-TEE), and some peripherals of the most recent device trees (`-scmi`) require it.

### BeaglePlay

Mainline U-Boot supports this board since 2023.10, and *binman* does all the assembly; the guide still uses the version of TI (2021.01) and a separate tool, `k3-image-gen`. Mainline, simplified from `doc/board/beagle/am62x_beagleplay.rst`:

```
$ git clone https://github.com/TexasInstruments-Sandbox/ti-linux-firmware.git   # signed by TI
$ make -C trusted-firmware-a CROSS_COMPILE=aarch64-linux-gnu- \
       ARCH=aarch64 PLAT=k3 TARGET_BOARD=lite SPD=opteed
$ make -C optee_os CROSS_COMPILE=arm-linux-gnueabihf- CROSS_COMPILE64=aarch64-linux-gnu- \
       CFG_ARM64_core=y PLATFORM=k3-am62x
$ cd u-boot
$ make O=../r5 am62x_beagleplay_r5_defconfig
$ make O=../r5 CROSS_COMPILE=arm-linux-gnueabihf- BINMAN_INDIRS=$PWD/../ti-linux-firmware
$ make O=../a53 am62x_beagleplay_a53_defconfig
$ make O=../a53 CROSS_COMPILE=aarch64-linux-gnu- BINMAN_INDIRS=$PWD/../ti-linux-firmware \
       BL31=$PWD/../trusted-firmware-a/build/k3/lite/release/bl31.bin \
       TEE=$PWD/../optee_os/out/arm-plat-k3/core/tee-raw.bin
```

Copy `tiboot3.bin` (from `r5`; for this board, the variant for *GP* devices), `tispl.bin` and `u-boot.img` (from `a53`) into an active FAT32 partition of 128 MB, type `c`. Hold USR while the power arrives.

To start from the eMMC afterwards, the ROM reads the first stage in the hardware boot partition, and the others from a FAT partition of the user area. From U-Boot, started from the SD card:

```
=> mmc dev 0 1
=> fatload mmc 1 ${loadaddr} tiboot3.bin
=> mmc write ${loadaddr} 0x0 0x400        # 512 KiB
=> ums 0 mmc 0                            # the eMMC appears as a disk on the PC
```

### FRDM i.MX93

The build fails first with `missing external blobs`: the firmware for memory training and BL31 must be in the directory of U-Boot.

```
$ sh firmware-imx-8.21.bin                # extracts, after acceptance of the NXP license
$ make -C trusted-firmware-a CROSS_COMPILE=aarch64-linux-gnu- PLAT=imx93 bl31
$ cd u-boot && make imx93_frdm_defconfig
$ cp ../trusted-firmware-a/build/imx93/release/bl31.bin .
$ cp ../firmware-imx-8.21/firmware/ddr/synopsys/lpddr4_[di]mem_[12]d_v202201.bin .
$ make -j$(nproc) CROSS_COMPILE=aarch64-linux-gnu-
$ sudo parted --script /dev/mmcblk0 mklabel gpt mkpart boot ext4 8MiB 72MiB
$ sudo dd if=flash.bin of=/dev/mmcblk0 bs=1k seek=32 conv=fsync
```

The container of the security processor (`mx93a1-ahab-container.img`) is also taken from the current directory. The guide ignores the warning about its absence, but the documentation of U-Boot asks for it: copy it from the package `firmware-sentinel` (or `firmware-ele-imx`) of NXP, which must correspond to the revision of the chip.

`parted` writes the table before `dd`: 32 KiB is after the GPT, so the order does not matter here. Leave more than 2 MiB before the first partition: the environment and a second copy of the boot loader are often stored there.

## Where to keep the environment {#sec-board-env}

The guides store the U-Boot environment in a file, `uboot.env`, of an ext4 partition: options `CONFIG_ENV_IS_IN_EXT4`, `ENV_EXT4_INTERFACE="mmc"`, `ENV_EXT4_DEVICE_AND_PART="0:4"` (STM32MP1), `"1:1"` (i.MX93), `"1:2"` (BeaglePlay). It is comfortable for work: the file can be copied and deleted from a PC. For a product, prefer two copies in a raw area ([chapter 10](#ch-uboot-env)): the code that writes ext4 in U-Boot has no journal, and a power cut during `saveenv` can damage the partition.

The guides format this partition with `-O ^metadata_csum`, because U-Boot does not maintain the checksums of the metadata when it writes. This remains a good precaution for any ext4 partition written by U-Boot, whatever its version.

## The network {#sec-board-network}

On the PC, a dedicated interface with a fixed address, and a TFTP server ([chapter 18](#ch-network-boot)):

```
$ nmcli con add type ethernet ifname enx00e04c3601 con-name board ip4 192.168.0.1/24
$ sudo apt install tftpd-hpa && cp zImage board.dtb /srv/tftp/
```

On the board:

```
=> setenv ipaddr 192.168.0.100; setenv serverip 192.168.0.1
=> saveenv; ping ${serverip}
=> tftp ${kernel_addr_r} zImage
```

The BeagleBone guide uses Ethernet *through the USB cable*, which works on the wireless variant too. U-Boot plays the role of a network adapter; its MAC addresses must be fixed, otherwise the PC sees a new interface at each boot:

```
=> setenv ethprime usb_ether
=> setenv usbnet_devaddr f8:dc:7a:00:00:02
=> setenv usbnet_hostaddr f8:dc:7a:00:00:01
```

The kernel must do the same to mount its root by NFS: `CONFIG_USB_GADGET`, `CONFIG_USB_MUSB_HDRC` and `CONFIG_USB_ETH` built in, not as modules, and `g_ether.dev_addr=… g_ether.host_addr=…` on the command line.

If `ethaddr` is not defined, the board has no MAC address: `CONFIG_NET_RANDOM_ETHADDR` creates one at random. In production, each device has its own, written in fuses, an EEPROM, or the environment.

A TFTP transfer that prints `T T T` receives no answer: look at the firewall of the PC, the address, and whether the file is readable by everyone. Run `sudo tcpdump -ni enx… port 69` to see whether the request arrives.

## The kernel and the root over NFS {#sec-board-kernel}

```
$ make ARCH=arm omap2plus_defconfig                     # BeagleBone
$ make ARCH=arm multi_v7_defconfig                      # STM32MP1
$ make ARCH=arm64 defconfig                             # both 64-bit boards
$ make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j$(nproc) Image.gz dtbs modules
```

`multi_v7_defconfig` and the arm64 `defconfig` support all boards: they are large and slow to build. For a product, start from them, then remove the other families in *Platform selection*.

```
=> setenv nfs root=/dev/nfs rw nfsroot=192.168.0.1:/srv/nfs,nfsvers=3,tcp
=> setenv bootargs console=ttySTM0,115200 ip=192.168.0.100 ${nfs}
=> setenv load_net 'tftp ${kernel_addr_r} zImage; tftp ${fdt_addr_r} stm32mp157a-dk1.dtb'
=> setenv bootcmd 'run load_net; bootz ${kernel_addr_r} - ${fdt_addr_r}'
=> saveenv; boot
```

`ip=` with only the address is enough on an isolated network. The kernel needs `CONFIG_ROOT_NFS`, `CONFIG_IP_PNP` and the Ethernet driver **built in**. On the PC, `/etc/exports`:

```
/srv/nfs  192.168.0.100(rw,no_root_squash,no_subtree_check)
```

`no_root_squash` lets the root of the board be root on these files. It is necessary here, and dangerous elsewhere: export only to this address, on a dedicated interface.

Three errors return in every session: `VFS: Unable to mount root fs via NFS` (server, version of NFS, or `exportfs -r` forgotten); `No working init found` (the program is for another architecture, or its dynamic loader is missing); a board that is slow or stops as soon as the network starts (the PHY or its regulator is described badly).

## Fixing the U-Boot environment without U-Boot {#sec-board-fwenv}

From Linux, `fw_printenv` and `fw_setenv` read the same area, if `/etc/fw_env.config` describes it exactly. For an environment in a file:

```
# file or device     offset   size
/boot/uboot.env      0x0      0x4000
```

The size is that of `CONFIG_ENV_SIZE`. If it is wrong, the message is `Warning: Bad CRC, using default environment`, and a write destroys the good content.

::: exercises
1. For your board, write a script that creates an *image file* of the SD card, without root privileges and without a card (`truncate`, `sfdisk`, `mkfs.ext4 -d`, `mcopy`, `dd conv=notrunc`), then a single command that writes it.
2. Compare this script with the `genimage.cfg` file of the same board in Buildroot (`board/`).
3. The guide proposes to test the board on SD card, then to write the eMMC. Write the sequence, including how you return to a working state if the eMMC is wrong.
:::
