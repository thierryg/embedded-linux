# Lab 07: toolchains and C libraries compared

Compiles one program with each toolchain found and compares sizes and dynamic loaders.

Explanations and questions: see "Lab 07" in the book.

## Files

| File | Content |
|---|---|
| `hello.c` | prints its C library, compiler and pointer size |
| `compare.sh` | builds, measures and runs it |

## Use

```sh
make deps       # once: installs the packages
make check
```

## Expected result

One block for each toolchain: glibc, musl, uClibc-ng.

## Notes

The uClibc-ng toolchains are created by lab 11 (arm64) and lab 00 (i686); missing ones are skipped.
