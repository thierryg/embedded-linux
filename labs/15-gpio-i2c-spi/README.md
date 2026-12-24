# Lab 15: GPIO, I2C and SPI from user space

Three programs without a library, on simulated devices.

Explanations and questions: see "Lab 15" in the book.

## Files

| File | Content |
|---|---|
| `i2ctemp.c` | reads an LM75 sensor |
| `spixfer.c` | SPI transfer |
| `gpiowatch.c` | drives a line, waits for edges on another |
| `spi-overlay.dts` | SPI controller made of GPIO lines |
| `test.sh` | test executed on the board |

## Use

```sh
make deps       # once: installs the packages
make
make check
```

## Expected result

`21.5 degrees`, `rising edge`, `lab 15: OK`.

## Notes

Needs labs 08, 09 and 14. On a board: check voltages before connecting anything.
