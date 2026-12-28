# Secure Boot, From the Fuses to the Files {#ch-secure-boot}

Section [*The chain of trust*](#sec-chain-of-trust) gave the principle: each stage verifies the next. This chapter goes through each link with its commands and its traps, on real processors.

## What it protects, and what it does not {#sec-sb-model}

Secure boot refuses to execute software **not signed by the manufacturer**. It therefore stops:

- someone who rewrites the memory of the device with a programmer;
- an attacker who has already entered through the network and wants to survive a restart (*persistence*).

It does not prevent the exploitation of a defect in the signed software, it does not hide anything (that is encryption), and it does not prevent the installation of an old signed version, unless a counter does so.

What must be trusted without verification: the processor, its ROM, the cryptographic hardware, and a few fuses. Only the last element is written by you. The manufacturer of the chip is thus part of the trust.

::: tip
Secure boot also takes a freedom away from the owner of the device. Think about it when the product is defined: some licenses (GPLv3, LGPLv3, for consumer products) require that the user can install a modified version ([chapter 34](#ch-licenses)), and some manufacturers offer a "developer" mode which erases the secrets.
:::

## The first link: ROM and fuses {#sec-sb-rom}

The fuses are small: 256 bits are used for the **hash of the public key**, not for the key itself. The boot loader contains the key; the ROM computes its hash, compares it with the fuses, and then uses the key to verify the signature.

```{.seq caption="Verification of the first boot loader" #fig-sb-rom}
participants: ROM, Fuses, Boot medium
Boot medium -> ROM: header, public key, signature
Fuses -> ROM: hash of the authorized key
ROM: hash(public key) = fuses?
Boot medium -> ROM: first boot loader, copied to internal SRAM
ROM: valid signature of what was copied?
ROM: executes it, or stops, or tries the second copy
```

The verification applies to the copy *in memory*, never to the medium: otherwise, an attacker who simulates the memory could supply another content at the second reading (*time of check to time of use*).

There are always **two steps**: burn the hash, then *close* the chip. Between the two, the ROM verifies and reports, but executes anyway. This interval serves to test. After it, everything is irreversible:

1. test the signed image with the chip open: no error in the report;
2. burn the hash on a few boards; test again;
3. close one board; test also that an **unsigned image is refused**;
4. close the JTAG and the recovery mode, or restrict them to signed programs;
5. only then, industrialize.

::: warning
A chip closed with a false hash or a lost key can only be thrown away. Use the possibility of several keys (four on most SoCs) and of revoking them; keep at least one of them in another place, never used.
:::

### NXP: HAB, AHAB, and the EdgeLock enclave {#sec-sb-ahab}

The i.MX6, 7 and 8M use HAB, with a list of commands (CSF) attached to the image. The i.MX8 (QuadMax, QuadXPlus) and i.MX9 use AHAB: images are put in *containers*, each with a signature and a table of four keys, the SRK (*Super Root Keys*). The fuses contain the hash of the table. On the i.MX93, the verification is made by a separate processor, the ELE.

The image has two sets of containers: the first is read by the ROM (firmware of the ELE, signed by NXP; firmware for the DRAM and SPL, signed by you), the second is loaded by SPL, which asks the ELE to verify it (BL31, OP-TEE, U-Boot). NXP supplies a tool in Python, SPSDK:

```
$ pip install spsdk
$ for i in 0 1 2 3; do openssl genrsa -out keys/srk$i.pem 4096; \
      openssl rsa -in keys/srk$i.pem -pubout -out keys/srk$i.pub; done
$ nxpimage bootable-image get-templates -f mimx9352 -t imx_boot_flash_singleboot -o ahab
```

The template must be completed with the paths and with the signature:

```yaml
containers:
  - binary_container: { path: mx93a1-ahab-container.img }     # signed by NXP
  - container:
      srk_set: oem
      used_srk_id: 0
      signer: keys/srk0.pem           # or the reference of a key in an HSM
      images: [ … ]
      srk_table:
        hash_algorithm: default
        srk_array: [ keys/srk0.pub, keys/srk1.pub, keys/srk2.pub, keys/srk3.pub ]
```

```
$ nxpimage -v bootable-image export -c ahab/bootable_image.yaml
$ nxpimage ahab verify -f mimx9352 -b bootable_image.bin
```

The export also writes a script (`…_nxpele.bcf`) with the eight fuses, words 128 to 135. On the board, U-Boot reads the report of the ELE:

`ahab_status` | Meaning
---|---
`ELE_NO_AUTHENTICATION_FAILURE_IND` (0xEE) | Container not signed
`ELE_BAD_KEY_HASH_FAILURE_IND` (0xFA) | Signed, but the table of keys does not correspond to the fuses: normal before they are burned
`ELE_BAD_SIGNATURE_FAILURE_IND` (0xF0) | Right table, wrong signature
`No Events Found!` | Everything is correct: the chip could be closed

: Reports of the i.MX93 {#tbl-ahab}

```
$ nxpele -p /dev/ttyACM0 -d uboot_serial -f mimx9352 batch …_nxpele.bcf      # IRREVERSIBLE
```

As long as the life cycle displays `OEM Open`, an unsigned image starts. `OEM Closed` makes the signature obligatory; it is one more operation, irreversible also.

### Raspberry Pi {#sec-sb-rpi}

On the Pi 4 and 5, the ROM verifies the firmware in the EEPROM with a key of Raspberry Pi; the OTP memory receives the hash of *your* RSA 2048 key. The configuration of the EEPROM and the image `boot.img` (a FAT image with the kernel, the device tree, the firmware) each have a `.sig` file, produced by the tools of the project `usbboot`. On the Pi 5, the firmware of the EEPROM must in addition be countersigned with your key. The private key of the device kept in the OTP memory can be read by root: protect the disk with it, but do not consider it a secret after an intrusion.

### PC: UEFI {#sec-sb-uefi}

[Section](#sec-uefi-secure-boot) describes the variables PK, KEK, db, dbx and the *shim*. The first link is before UEFI: Intel Boot Guard or AMD Platform Secure Boot verify the firmware itself. If they are not active, whoever can write the SPI flash replaces everything. U-Boot can also offer UEFI Secure Boot (`CONFIG_EFI_SECURE_BOOT`), and Android has its own chain (AVB, with `vbmeta`).

## The second link: U-Boot and the FIT image {#sec-sb-fit}

U-Boot was verified; it contains a public key; it verifies the kernel. [Section](#sec-verified-boot) and [lab 10](#lab-10) show the creation of a signed FIT image. Here are three points that decide whether it is really safe.

### `CONFIG_FIT_SIGNATURE` is not sufficient {#sec-sb-required}

With this option and no key marked as *required*, U-Boot displays the result of the verification and starts anyway. The key must have the property `required` in the device tree of U-Boot. `mkimage -K u-boot.dtb -r` writes it; or, to avoid modifying a compiled file, `tools/key2dtsi.py` transforms a public key into a source file, included at compilation:

```
$ tools/key2dtsi.py --required-conf keys/dev.pub board/me/dev-key.dtsi
CONFIG_DEVICE_TREE_INCLUDES="dev-key.dtsi"
```

### Sign the configuration, not the parts {#sec-sb-conf}

`required` can be `"image"` or `"conf"`, and the choice is not a detail. If each part (kernel, device tree, initramfs) has its own signature, an attacker can take the kernel of one release and the device tree of another: *each signature is authentic*, but the combination was never approved. An old device tree which leaves the UART console open, with a recent kernel, passes the verification.

[Lab 21](#lab-21) carries out this attack with the real verification code of U-Boot:

```{.sh include="21-security/fit.sh" snippet="mix"}
```

```
signature on the parts
v2.itb: accepted
mixed.itb: accepted                <- the attack succeeds
signature on the configuration
c2.itb: accepted
cmixed.itb: refused
```

In a signed configuration, `sign-images = "kernel", "fdt", "ramdisk";` lists the parts, and their hashes enter into the signature:

```dts
conf-1 {
	kernel = "kernel"; fdt = "fdt"; ramdisk = "ramdisk";
	signature-1 {
		algo = "sha256,rsa4096"; key-name-hint = "dev";
		sign-images = "kernel", "fdt", "ramdisk";
	};
};
```

### Everything around {#sec-sb-around}

A chain is worth its weakest link. After the signature, the following doors remain open in many products:

Door | Closing it
---|---
The prompt of U-Boot | `CONFIG_BOOTDELAY=-2`; or a password (`CONFIG_AUTOBOOT_STOP_STR_CRYPT`)
The environment, writable | `CONFIG_ENV_IS_NOWHERE`, or `CONFIG_ENV_WRITEABLE_LIST` with the few variables really necessary
`bootargs`: `init=/bin/sh`, `root=…` | Command line in the signed device tree, or in the kernel (`CONFIG_CMDLINE_FORCE`)
Other formats: `bootm` of old images, `booti`, `go`, `bootelf` | Disable these commands; `CONFIG_LEGACY_IMAGE_FORMAT=n`
Network, USB, standard boot | Disable them in the production version
`saveenv`, `mw`, `md`, `fuse` | Same
An old signed version | Counter in fuses, RPMB or TPM, compared by the boot loader
JTAG | Fuse

: What to close in U-Boot {#tbl-sb-doors}

The kernel does not read a command line better than another: `CONFIG_CMDLINE` alone is only a default value, used if the boot loader supplies nothing. Only `CONFIG_CMDLINE_FORCE` ignores it (available according to the architecture).

## The third link: the root file system {#sec-sb-rootfs}

The kernel is verified in one time, because it is entirely loaded. A root file system of 500 MB cannot be: reading it all takes ten seconds. Hence [dm-verity]{.idx}: the partition is divided into blocks of 4 KiB; the hashes of the blocks form other blocks, hashed again, until only one value remains, the **root hash**. When a block is read, the kernel verifies its hash and the path up to the root, with a cache.

![Tree of hashes of dm-verity](figures/ch27-verity.pdf){#fig-verity width=95%}

A SHA-256 hash has 32 bytes, so a block contains 128 of them, and the number of levels is the logarithm in base 128 of the number of blocks, rounded up:

$$\text{levels} = \left\lceil \log_{128}(\text{number of blocks}) \right\rceil$$

A 1 GiB partition has 262,144 blocks, thus 3 levels, and the tree costs less than 1% of the space. In lab 21:

```
Data blocks:            733
Hash blocks:            7
image: 3002368 bytes, hash tree: 32768 bytes
```

733 blocks give 6 blocks of hashes, plus one for the upper level: 7, and a header of one block.

```{.sh include="21-security/verity.sh" snippet="format"}
```

```{.sh include="21-security/verity.sh" snippet="check"}
```

One modified byte, and the verification says where:

```
Verification failed at position 1499136.
Verification of data area failed.
```

(`veritysetup verify` reads everything in user space: no device is created, no privilege is needed. The kernel does the same at each reading.) The attacker can of course compute a new tree; they obtain another root hash, which they cannot sign.

dm-verity is one *target* of the [device mapper]{.idx}, the layer of the kernel that creates a block device from others. `dm-crypt` encrypts, `dm-integrity` detects random or malicious changes on a *writable* device (with twice the writing), and `linear` concatenates. They can be stacked.

### Who supplies the root hash? {#sec-sb-roothash}

It must itself be verified. Three solutions:

1. **In the kernel command line**, in the signed FIT image, without an initramfs: `CONFIG_DM_INIT` creates the device at startup:

```
dm-mod.create="vroot,,,ro,0 5864 verity 1 /dev/mmcblk0p2 /dev/mmcblk0p3 4096 4096 733 1
 sha256 <root hash> <salt>" root=/dev/dm-0 rootwait
```

   (on one line; 5864 is the size in sectors of 512 bytes, 733 × 8.)

2. **In a signed initramfs**, which executes `veritysetup open`. More flexible: choice of the slot, display of an error.
3. **By a separate signature**, verified by the kernel: `veritysetup open --root-hash-signature=roothash.p7s`, with `CONFIG_DM_VERITY_VERIFY_ROOTHASH_SIG` and the certificate in the keys of the kernel; the parameter `dm_verity.require_signatures=1` makes it obligatory.

What should be done when a block is wrong? By default the reading fails, and the program receives an I/O error. `restart_on_corruption` restarts, which allows the change of slot; without a counter it produces an infinite loop. `ignore_corruption` is only for tests.

dm-verity requires a **strictly** read-only partition: mounting an ext4 *read-only* can still replay the journal and write. Use SquashFS or EROFS, or mount with `noload`.

### Others {#sec-sb-others}

- **fs-verity**: the same tree, but per file (ext4, f2fs, btrfs). For large files in a writable partition: applications, models, containers.
- **UBI**: dm-verity needs a block device: `ubiblock`, read-only.
- **IMA/EVM**: verification of each file with a signature in an extended attribute ([section](#sec-ima)).
- **Modules**: `CONFIG_MODULE_SIG_FORCE`; useless if they are all in a root protected by dm-verity, and still a good defense against root.
- **Lockdown** (`CONFIG_SECURITY_LOCKDOWN_LSM`): prevents root from modifying the running kernel (`/dev/mem`, `kexec` of an unsigned image, eBPF…).

## Encryption {#sec-sb-crypt}

A signature does not hide. To protect the *data* of a stolen device: `dm-crypt`, with LUKS2 for the management of the keys, on the partition; or `fscrypt` per directory (ext4, f2fs, UBIFS).

```
# cryptsetup luksFormat --type luks2 /dev/mmcblk0p4 key
# cryptsetup open /dev/mmcblk0p4 data --key-file key
```

The whole difficulty is the origin of the key, because nobody types a password on a thermostat. It must come from the hardware: [the next chapter](#ch-keys). Neither dm-crypt nor dm-verity replaces the other: encryption without authentication lets an attacker modify at random without being detected.

Encrypting the *system*, too, protects your code against a competitor with a programmer, but slows the boot, and a single key common to the whole range will be extracted some day.

## Testing the refusals {#sec-sb-tests}

A chain that accepts the right image has proved nothing. For each release, automatically: image with one bit changed, unsigned image, image signed with another key, mixed image, old version, modified command line, environment with `init=/bin/sh`, corrupted block in the root, empty partition. All these cases must be refused, *and the board must remain recoverable*.

::: exercises
1. With the lab, add an initramfs to the FIT image and forget it in `sign-images`. Is the image accepted? Can the attacker replace the initramfs?
2. How many levels and how many blocks of hashes for a root of 200 MB? Check with `veritysetup format`.
3. Write the sequence of operations of a factory that closes 1000 boards per day. At which moment is an error still repairable?
4. In QEMU ([lab 10](#lab-10)), make U-Boot start a shell in spite of the signature, by the environment. Then close this door.
:::
