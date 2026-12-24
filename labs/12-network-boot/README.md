# Lab 12: network boot

U-Boot loads the kernel by TFTP; Linux mounts its root file system by NFS.

Explanations and questions: see "Lab 12" in the book.

## Files

| File | Content |
|---|---|
| `ganesha.conf` | NFS server in user space |
| `server.sh` | prepares the directory, starts and stops the server |
| `netboot.exp` | types the U-Boot commands |
| `run.sh, test.sh` | start and test |
| `dnsmasq.conf, exports` | examples for a real network; not used by the test |

## Use

```sh
make deps       # once: installs the packages
# in the container, as root, with one more capability:
docker run --rm -it --cap-add DAC_READ_SEARCH -v "$PWD:/book" \
    -v embedded-lab:/work embedded-lab 12-network-boot/test.sh
```

## Expected result

`lab 12: OK`, and `/` mounted from `10.0.2.2:/target`.

## Notes

Needs labs 08 to 10. Run the command from the top directory of the project.
