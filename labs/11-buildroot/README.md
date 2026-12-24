# Lab 11: Buildroot with your own packages

A complete system from one command, with an external tree that contains two packages.

Explanations and questions: see "Lab 11" in the book.

## Files

| File | Content |
|---|---|
| `build.sh` | downloads Buildroot, configures, compiles |
| `external/configs/` | arm64 and i686 configurations |
| `external/package/labd/` | small HTTP status daemon, with user and init script |
| `external/package/labinfo/` | command that shows the versions |
| `external/board/emblab/` | kernel, BusyBox configurations, added files |
| `run.sh` | starts the arm64 system |
| `test.sh, login.exp` | automatic test |

## Use

```sh
make deps       # once: installs the packages
make            # about an hour the first time, 10 to 15 GB
make run        # root, no password
curl http://127.0.0.1:8080/    # from another terminal
make check
```

## Expected result

`system: OK`, with uClibc-ng 1.0.60 and BusyBox 1.38.0.

## Notes

Buildroot refuses a `PATH` that contains spaces.
