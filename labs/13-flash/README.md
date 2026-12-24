# Lab 13: raw flash, UBI and overlay

JFFS2 on NOR, UBI with SquashFS and UBIFS on NAND, overlay and factory reset, on simulated chips.

Explanations and questions: see "Lab 13" in the book.

## Files

| File | Content |
|---|---|
| `build.sh` | SquashFS, UBIFS and UBI images |
| `ubitool.c` | attaches UBI with an offset, creates a block device |
| `test.sh` | the whole lab, executed on the board |

## Use

```sh
make deps       # once: installs the packages
make
make check
```

## Expected result

`factory settings`, then `lab 13: OK`.

## Notes

Needs labs 08 and 09.
