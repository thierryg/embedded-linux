# Lab 04: pipes

Does what a shell does for `a | b`, then receives log lines through a named pipe.

Explanations and questions: see "Lab 04" in the book.

## Files

| File | Content |
|---|---|
| `pipeline.c` | `pipe()`, `dup2()`, two children |
| `fifolog.c` | logger that reads a FIFO and rotates its file |

## Use

```sh
make deps       # once: installs the packages
make
./build/native/pipeline 'yes' 'head -n 2'
./build/native/fifolog /tmp/lab.fifo /tmp/lab.log 1000 &
echo 'door open' > /tmp/lab.fifo; cat /tmp/lab.log
make check check-arm
```

## Expected result

`statuses: 141 0`: `yes` was killed by `SIGPIPE` (128 + 13).
