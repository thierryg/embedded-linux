# Lab 10: U-Boot and signed images

Starts a signed FIT image from U-Boot and shows that an altered image is refused.

Explanations and questions: see "Lab 10" in the book.

## Files

| File | Content |
|---|---|
| `uboot.config` | options added to `qemu_arm64_defconfig` |
| `image.its` | description of the FIT image |
| `build.sh` | U-Boot, keys, image, disk |
| `run.sh` | starts the board |
| `test.sh` | starts the good disk, then the altered one |

## Use

```sh
make deps       # once: installs the packages
make
make run                     # press a key for the U-Boot prompt
./run.sh disk-bad.img        # refused
make check
```

## Expected result

`sha256,rsa2048:dev+ OK` for the good image, `Bad hash value` for the altered one.

## Notes

Needs labs 08 and 09. The keys are created in `$LAB_WORK`: they are for the lab only.
