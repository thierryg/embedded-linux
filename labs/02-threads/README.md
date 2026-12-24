# Lab 02: threads

Shows a data race and two corrections, then an acquisition thread with a bounded buffer.

Explanations and questions: see "Lab 02" in the book.

## Files

| File | Content |
|---|---|
| `race.c` | one counter: unprotected, with a mutex, atomic |
| `sensor.c` | periodic producer, ring buffer, condition variable |

## Use

```sh
make deps       # once: installs the packages
./build/native/race
./build/native/sensor
make check check-arm
```

## Expected result

The unprotected total is usually wrong, but not always: a correct result proves nothing. `sensor` ends with `produced 100, processed 83, dropped 17` or close numbers.

## Notes

Compile `race.c` with `-fsanitize=thread` to see the race reported.
