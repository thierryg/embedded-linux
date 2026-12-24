# Lab 20: MBR, GPT, UEFI and U-Boot on a PC

Starts an x86-64 virtual PC in four ways, and compares the partition tables.

| Command | Sequence |
|---|---|
| `make run-mbr` | BIOS, our MBR, our partition boot sector |
| `make run-uefi` | UEFI firmware (OVMF), Linux as an EFI program |
| `make run-payload` | UEFI firmware, U-Boot as an EFI program, Linux |
| `make run-firmware` | U-Boot in place of the firmware, Linux as an EFI program |

Explanations and questions: see "Lab 20" and the chapter "MBR, GPT, and UEFI" in the book.

## Files

| File | Content |
|---|---|
| `mbr.S` | master boot record in 16-bit assembly |
| `vbr.S` | boot sector of a partition |
| `x86_64.config` | kernel fragment on top of `allnoconfig` |
| `init` | first program of the initramfs: tells how the machine was started |
| `uboot-firmware.config` | added to `qemu-x86_64_defconfig` |
| `uboot-payload.config` | added to `efi-x86_payload64_defconfig` |
| `build.sh`, `run.sh`, `test.sh` | build, start, test |

## Use

```sh
make deps       # once: installs the packages
make            # an x86-64 machine is necessary (native compiler)
make check
```

## Expected result

Four lines `ok`, then `lab 20: OK`.

## Notes

`run.sh` looks for OVMF in `/usr/share/OVMF`, its place in Debian and Ubuntu. Other
distributions use other directories: set `OVMF_DIR`.
Do not write `u-boot.rom` to a real PC: it is only for QEMU.
