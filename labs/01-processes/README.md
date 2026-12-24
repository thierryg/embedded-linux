# Lab 01: processes

Creates processes, decodes their status, and supervises services.

Explanations and questions: see "Lab 01" in the book.

## Files

| File | Content |
|---|---|
| `spawn.c` | `fork()`, `execvp()`, `wait4()`, exit status and resources |
| `supervisor.c` | restarts services that die, adopts orphans, stops cleanly |

## Use

```sh
make deps       # once: installs the packages
make
./build/native/spawn sh -c 'exit 3'
./build/native/supervisor 'sleep 1000' 'exit 1'    # Ctrl+C to stop
make check check-arm
```

## Expected result

`spawn` prints `exit status 3`; the supervisor restarts the second command every second.
