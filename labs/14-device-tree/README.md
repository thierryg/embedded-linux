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
| `gateway/acme-a100.dtsi`, `acme-gateway.dts` | complete example: an invented chip and its board |
| `gateway/acme-clock-card.dtso` | overlay of an optional card |
| `gateway/bindings/` | binding (YAML schema) of the device used by `labblink.c` |
| `gateway/build.sh` | compiles, merges, and checks the example |
| `gateway/mistakes.sh` | makes the mistakes described in the book and verifies the messages |
| `gateway/blob.sh` | shows the binary format; counts the device tree files of the kernel |
| `gateway/Dockerfile` | image with the tools of these three scripts |

## Use

```sh
make deps       # once: installs the packages
make
make check
make gateway    # complete example; needs only dtc (and dtschema for the full check)
make docker     # the three scripts of gateway/ in a container
```

## Expected result

`blinking every 200 ms`, about ten toggles in one second, `lab 14: OK`.

## Notes

Needs labs 08 and 09.
