# Lab 17: latency with PREEMPT_RT

Periodic real-time thread that measures its own latency, on two kernels.

Explanations and questions: see "Lab 17" in the book.

## Files

| File | Content |
|---|---|
| `latency.c` | measuring loop: `SCHED_FIFO`, `mlockall()`, absolute dates |
| `test.sh` | idle, then loaded |

## Use

```sh
make deps       # once: installs the packages
make
make check      # standard kernel, then PREEMPT_RT
```

## Expected result

Two results for each kernel. **Under QEMU the numbers are meaningless**: they only show that the program works. Measure on a real board.

## Notes

Needs labs 08 (`make` and `make rt`) and 09.
