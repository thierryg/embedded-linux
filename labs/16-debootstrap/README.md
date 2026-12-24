# Lab 16: a Debian root file system

Installs Debian 13 for arm64 in two stages, without registering an emulator on the host.

Explanations and questions: see "Lab 16" in the book.

## Files

| File | Content |
|---|---|
| `build.sh` | first stage and ext4 image |
| `first-boot` | second stage, executed by the board as init |
| `run.sh` | starts the board |
| `login.exp, test.sh` | automatic test |

## Use

```sh
make deps       # once: installs the packages
# in the container, as root:
docker run --rm -it -v "$PWD:/book" -v embedded-lab:/work \
    embedded-lab 16-debootstrap/test.sh
```

## Expected result

`Debian GNU/Linux 13 (trixie) on aarch64`, then `lab 16: OK`.

## Notes

Needs lab 08. The second stage takes several minutes in emulation. Run the command from the top directory of the project.
