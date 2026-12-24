# Lab 09: a BusyBox root file system

Builds the smallest useful system: initramfs, ext4 and SquashFS, without root privileges.

Explanations and questions: see "Lab 09" in the book.

## Files

| File | Content |
|---|---|
| `busybox.config` | BusyBox options changed from the default |
| `skeleton/` | `inittab`, `rcS`, and the other files of `/etc` |
| `build.sh` | compiles BusyBox and creates the images |
| `test.sh` | test executed on the board |

## Use

```sh
make deps       # once: installs the packages
make
make run          # Enter for a shell; Ctrl+A X to quit
make run-ext4
make run-squash
make check
```

## Expected result

`system ready after …`, then `lab 09: OK`.

## Notes

Needs lab 08 to start.
