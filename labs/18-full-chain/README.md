# Lab 18: the complete chain

Starts the board as real hardware does: QEMU receives only U-Boot and a disk. U-Boot shows a menu
and starts Linux 7.3.11, which mounts a Buildroot system (uClibc-ng 1.0.60, BusyBox 1.38.0) and
starts an application.

Explanations and questions: see "Lab 18" in the book.

## Files

| File | Content |
|---|---|
| `uboot.config` | options added to `qemu_arm64_defconfig` |
| `extlinux.conf` | boot menu: normal system, rescue system |
| `genimage.cfg` | partitions of the disk |
| `build.sh` | compiles U-Boot, collects the system of lab 11, creates the disk |
| `run.sh` | starts the board (`run.sh keep`: keep the changes made on the disk) |
| `chain.exp`, `test.sh` | automatic test of each link |

## Use

```sh
make deps       # once: installs the packages
make            # U-Boot and the disk
make run        # root, no password; Ctrl+A X to quit
curl http://127.0.0.1:8080/    # from another terminal
make check
```

## Expected result

Ten lines `ok`, then `lab 18: OK`.

## Notes

Uses the system of lab 11 and builds it if it is missing: about an hour the first time.
Lab 10 shows the other way to start from U-Boot, with a signed image.
