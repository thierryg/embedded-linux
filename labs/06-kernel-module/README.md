# Lab 06: a kernel module

A minimal module, then a character driver with its test program.

Explanations and questions: see "Lab 06" in the book.

## Files

| File | Content |
|---|---|
| `hello.c` | parameters, initialization, exit |
| `labdev.c` | FIFO device: read, write, poll, ioctl, sysfs |
| `labdev.h` | interface shared with the programs |
| `labtest.c` | tests the driver from user space |

## Use

```sh
make deps       # once: installs the packages
make            # for the kernel of lab 08
make check      # loads and tests the modules in QEMU
```

## Expected result

Thirteen lines `ok`, then `lab 06: OK`.

## Notes

Needs labs 08 and 09. To compile for your own kernel, see the header of the `Makefile`; prefer a virtual machine for loading it.
