# Lab 14: the device tree

Adds a LED, a button and a device to the board with an overlay; a platform driver uses the last one.

Explanations and questions: see "Lab 14" in the book.

## Files

| File | Content |
|---|---|
| `lab-overlay.dts` | the overlay |
| `build-dtb.sh` | extracts the tree of QEMU and applies an overlay |
| `labblink.c` | platform driver with managed resources |
| `test.sh` | test executed on the board |

## Use

```sh
make deps       # once: installs the packages
make
make check
```

## Expected result

`blinking every 200 ms`, about ten toggles in one second, `lab 14: OK`.

## Notes

Needs labs 08 and 09.
