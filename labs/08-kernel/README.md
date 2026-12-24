# Lab 08: a minimal kernel

Configures Linux from `allnoconfig` with commented fragments, checks the result, and compiles it.

Explanations and questions: see "Lab 08" in the book.

## Files

| File | Content |
|---|---|
| `virt.config` | options for the QEMU `virt` machine and all labs |
| `rt.config` | additions for PREEMPT_RT |
| `build.sh` | downloads, configures, verifies, compiles |

## Use

```sh
make deps       # once: installs the packages
make        # $LAB_WORK/out/kernel/Image
make rt     # $LAB_WORK/out/kernel-rt/Image
make run    # needs the initramfs of lab 09
```

## Expected result

An image of about 13 MB; no line `not set as requested`.
