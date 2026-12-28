# Labs 21 and 22: Security and Integration {#ch-labs-security}

These two labs need neither the virtual board nor root privileges: everything happens in user space, with the same tools as on a PC build server. They were written for this edition, and accompany the parts *Real Boards* and *Security in Depth*.

## Lab 21: Keys, Signatures, and Confinement {#lab-21}

**Goal.** Create a small PKI, use it to sign a firmware and an update, attack each protection, and restrict a program.

**You need** the packages of `make deps`, and lab 10 for the program `fit_check_sign`. **Files.** `labs/21-security/`.

File | Subject | Chapter
---|---|---
`message.sh` | Hybrid encryption, signature, silent change with AES-CTR | [Cryptography](#sec-asymmetric)
`pki.sh`, `pki.cnf` | Authority, three profiles, mutual TLS 1.3 | [PKI](#sec-pki), [TLS](#sec-tls)
`pages.c` | Protection by page | [MMU](#sec-mmu)
`fit.sh` | Mixing the parts of two signed images | [FIT image](#sec-sb-conf)
`verity.sh` | Hash tree, signed root hash | [dm-verity](#sec-sb-rootfs)
`hsm.sh` | Key in a PKCS#11 token | [HSM](#sec-pkcs11)
`rawsock.c`, `caps.sh` | Capabilities | [Capabilities](#sec-capabilities)
`confine.c` | seccomp, strict and filter | [seccomp](#sec-seccomp)
`rawsock.service` | Hardening with systemd | [systemd](#sec-systemd-hardening)
`bundle.sh` | Signed update | [Bundle](#sec-ab-bundle)

: Files of lab 21 {#tbl-lab21}

```
$ cd labs/21-security
$ make check                       # everything that needs no privilege
# make check-root                  # capabilities: as root, in the container
```

1. Read `pki.cnf`, then create the authority and the certificates by hand, following `pki.sh`. Look at a certificate with `openssl x509 -text`.
2. Launch the TLS session. Remove `-cert host.crt -key host.key`: who refuses, and with which message?
3. Execute `fit.sh`. Why is the mixed image accepted in the first case? Look at the two with `dumpimage -l`.
4. Execute `verity.sh`, then change the first byte of `hash.img`. Which message appears?
5. Execute `confine` in its four modes, with `strace` the first time.
6. Launch `systemd-analyze security --offline=true ./rawsock.service`, remove an option, and compare.

**What went wrong while writing it.** Four errors of the first version are more instructive than the result. The strict seccomp mode failed because Docker had already installed a filter; the return value was not checked, and the shell started: *a protection that fails in silence is worse than none*. `setpriv --no-new-privs` seemed to have no effect: the capability came from the file before the attribute was tested in a second execution. RAUC refused a correct signature, because the certificate was made for signing code, and RAUC expected another purpose. Finally, the TLS server closed before the message: its input was at end of file.

**Questions.** (1) Why does the authority ignore the extensions of the request? (2) The root hash is public: why must it be signed? (3) In `hsm.sh`, the PIN is in the script. What does the HSM still protect? (4) `caps.sh` copies the program into `/var/tmp`. Why would `/tmp` mounted with `nosuid` give another result?

**Answers.** (1) Otherwise the requester could write `CA:true`. (2) Because an attacker can compute the hash of *their own* image: what matters is who chose it. (3) The key cannot be taken away: a thief of the script can sign as long as they have access to the machine, not afterwards. (4) `nosuid` also ignores the capabilities of files.

## Lab 22: Integration and Bug Hunt {#lab-22}

**Goal.** Cross-compile a library and two programs with three build systems, separate staging and target, then find three errors in a program with the observation tools.

**You need** the arm64 compiler, `qemu-user`, Meson, CMake, `pkg-config`, `strace`, `ltrace`, `gdb`, `valgrind`. **Files.** `labs/22-integration/`; explanations in chapters [38](#ch-integration) and [39](#ch-app-debugging).

```
$ cd labs/22-integration
$ make                             # build/arm64/staging and build/arm64/target
$ make check
```

1. Without reading `build.sh`, compile `libtrack` with Meson for arm64, and install it in a staging directory.
2. Compile `player` with it. Which variables of `pkg-config` were necessary?
3. Write the toolchain file for CMake, and compile `lister`.
4. Make the target directory, strip it, compare the sizes, and execute it with `qemu-aarch64`.
5. Open `remote/remote.c`, but do not look for the errors by reading: `remote` accuses the driver, then stops at exit. Use the tools.

Result:

File | Staging | Target
---|---:|---:
`libtrack.so.1.2.0` | 71,072 | 67,344
`player` | 72,760 | 67,696
`lister` | 72,272 | 67,680

: Sizes in bytes; most of each file is alignment to 64 KiB pages, required by arm64 {#tbl-lab22-sizes}

**Questions.** (1) Why does `player` display `/usr/share/track` and not the path of staging? (2) `libtrack.so` is not in target. Who needed it? (3) Which of the three errors would `valgrind` have found alone?

**Answers.** (1) The prefix is compiled into the library; `DESTDIR` acts only on the copy. (2) The linker, through `-ltrack`. (3) Only the last: the two others are errors of logic, without any illegal access to memory.
