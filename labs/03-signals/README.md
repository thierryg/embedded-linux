# Lab 03: signals

Catches, ignores and blocks signals; then handles them without a handler.

Explanations and questions: see "Lab 03" in the book.

## Files

| File | Content |
|---|---|
| `sigdemo.c` | `sigaction()`, `sigprocmask()`, `sigpending()` |
| `reload.c` | `signalfd()`, `timerfd`, `poll()`; reloads its configuration on `SIGHUP` |

## Use

```sh
make deps       # once: installs the packages
make
./build/native/sigdemo &
kill -USR1 $!; sleep 1; kill -TERM $!
make check check-arm
```

## Expected result

`sigdemo` reports the signal, its sender, and a clean stop.
