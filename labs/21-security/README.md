# Lab 21: Keys, signatures, and confinement

Creates a small PKI, signs a firmware image and an update with it, attacks each protection, and restricts a program.

Explanations and questions: see "Lab 21" in the book.

## Files

| File | Content |
|---|---|
| `message.sh` | hybrid encryption (RSA-OAEP and AES), signature; a change that AES-CTR does not detect |
| `pki.sh`, `pki.cnf` | authority, server, client and code signing certificates; mutual TLS 1.3 session |
| `pages.c` | rights of memory pages with `mprotect()` |
| `fit.sh` | exchanges the parts of two signed FIT images |
| `verity.sh` | hash tree of a SquashFS image, signed root hash |
| `hsm.sh` | a key that never leaves a PKCS#11 token (SoftHSM) |
| `bundle.sh` | signed RAUC update, and a forgery |
| `rawsock.c`, `caps.sh` | the same program as root, as a user, and with one capability |
| `confine.c` | seccomp: strict mode and filter |
| `rawsock.service` | systemd unit restricted step by step |
| `test.sh` | runs everything |

## Use

```sh
make deps         # once: installs the packages
make check        # no privilege needed
make check-root   # capabilities: as root, in the container
```

`fit.sh` uses `fit_check_sign`, compiled by lab 10; without it, this part is skipped. Set
`FIT_CHECK_SIGN` if the program is elsewhere.

## Expected result

`mixed.itb: accepted` (the attack succeeds when only the parts are signed), then `cmixed.itb: refused`, and
`lab 21: OK` at the end.

## Notes

The keys are created in `build/`: they are for the lab only. In a Docker container, `confine strict`
fails with *Invalid argument*, because Docker has already installed a filter; add
`--security-opt seccomp=unconfined` to see it work.
