# Lab 00: the 2010 system with current versions

Brings the i386 system of the original course (Buildroot 2009.11, Linux 2.6.30, uClibc 0.9.30, BusyBox 1.15) to current versions, and shows what happens to an old kernel configuration. The files in `examples/` are read, never modified.

Explanations and questions: see "Lab 00" in the book.

## Files

| File | Content |
|---|---|
| `migrate-kernel.sh` | converts `examples/config_linux` to Linux 7.3 and lists the lost options |
| `modern-i686.config` | options to correct after the migration |
| `run.sh` | starts the i686 system in QEMU |

## Use

```sh
make deps       # once: installs the packages
make migrate    # a few minutes
make            # builds the system with Buildroot: long
make run        # log in as root, no password; Ctrl+A X to quit
make check
```

## Expected result

`make check` ends with `system: OK`. The options lost are in `$LAB_WORK/build/linux-i686/lost.txt`.

## Notes

Needs the archive of Linux (downloaded by the script). Start with `make migrate`; `make` also uses its result.
