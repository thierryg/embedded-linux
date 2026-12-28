# Lab 22: Integration and bug hunt

Cross-compiles a library and two programs with Meson, Make and CMake, then finds three errors in a program.

Explanations and questions: see "Lab 22" in the book.

## Files

| File | Content |
|---|---|
| `libtrack/` | shared library, built with Meson |
| `player/` | program built with a Makefile and `pkg-config` |
| `lister/` | program built with CMake |
| `arm64.ini`, `arm64.cmake` | description of the target for Meson and CMake |
| `build.sh` | builds the three, separates staging and target |
| `remote/remote.c` | program with three deliberate errors |
| `remote/hunt.sh` | finds them with `strace`, `ltrace`, `gdb` and `valgrind`, and corrects them |
| `test.sh` | runs everything |

## Use

```sh
make deps       # once: installs the packages
make            # build/arm64/staging and build/arm64/target
make check
```

## Expected result

The two programs run in `qemu-aarch64`; `no error left`, then `lab 22: OK`.

## Notes

`remote.c` must not be used as an example: do not correct it, the lab would lose its subject.
