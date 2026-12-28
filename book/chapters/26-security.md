# Security, Secure Boot, and Updates {#ch-security}

A connected device is attacked within minutes of its installation, by programs, without any malice towards you in particular. It is also in the hands of its user, or of a thief. Security is not an option added at the end: it
decides the partitioning, the boot, and the production process.

This chapter gives the essential measures. The part [Security in Depth](#ch-crypto) explains each of them: cryptography, hardware barriers, secure boot, keys, confinement, and maintenance.

## The basics {#sec-security-basics}

- **No common password.** Each device has its own, or none until the user has chosen one. Several countries forbid default passwords by law.
- **No useless service.** `ss -tlnp` should show a list you can explain. Neither telnet nor a debug port in production.
- **No root for the application.** One user per service; capabilities if necessary (`CAP_NET_BIND_SERVICE`); `NoNewPrivileges`, `ProtectSystem`, seccomp.
- **Compiler protections**: `-D_FORTIFY_SOURCE=3 -fstack-protector-strong -fPIE -Wl,-z,relro,-z,now`. Buildroot and Yocto have options for the whole system.
- **Kernel**: disable what you do not use, `CONFIG_STRICT_KERNEL_RWX`, `CONFIG_MODULE_SIG_FORCE`, `kernel.dmesg_restrict=1`.
- **Update.** The most important one: a device that cannot be corrected is vulnerable after the first discovery.

## The chain of trust {#sec-chain-of-trust}

Each stage checks the next one before executing it. The first, the **root of trust**, is in hardware and cannot be changed.

![Chain of trust from the fuses to the application](figures/ch26-trust.pdf){#fig-trust width=100%}

- **Boot ROM → SPL/U-Boot**: hash of the manufacturer's public key in fuses. Irreversible.
- **U-Boot → kernel**: signed FIT image, done in [lab 10](#lab-10).
- **Kernel → root file system**: [dm-verity]{.idx} on a read-only file system. A tree of hashes covers each block; the root of the tree is in the signed image. An altered block is refused when it is read, so there is no delay at boot.
- **Data**: encryption with `dm-crypt` or fscrypt; the key is protected by a TPM, a secure element, or OP-TEE, never in a script.

```
$ veritysetup format rootfs.squashfs rootfs.verity     # prints the root hash
# veritysetup open /dev/mmcblk0p2 root /dev/mmcblk0p3 <root hash>
```

A signature proves the origin, not the absence of defects: an attacker can install an *old signed version* with a known vulnerability. Protection against return to an old version uses a counter that only increases (fuses, eMMC RPMB).

**The private keys** are the most valuable object of the project. Keep them outside the source repository and the build server, in a hardware module (HSM), with a tested backup. Whoever loses the key can never again update the devices; whoever steals it controls them all.

## Updates {#sec-updates}

An update must survive a power cut at any moment. The usual solution has two copies of the system:

![Update with two slots](figures/ch26-ab.pdf){#fig-ab width=95%}

```{.seq caption="An A/B update with automatic return" #fig-ab-seq}
participants: Update client, Slot B, U-Boot, Application
Update client: download, check the signature
Update client -> Slot B: write the new system
Update client -> U-Boot: next = B, tries = 3
U-Boot -> Slot B: boot, tries = 2
Slot B -> Application: start
Application: self-test: network, sensors, …
Application -> U-Boot: success: B is the good slot
U-Boot: (otherwise, after 3 failures, back to A)
```

The step that everybody forgets is the *self-test*. A system that boots but has lost its network can never be corrected again: the test must include "I can contact the update server".

Tool | Approach
---|---
[RAUC]{.idx} | A/B slots, signed bundles, D-Bus; integrates with U-Boot, Barebox, GRUB
[SWUpdate]{.idx} | Very flexible, script-based description, local web interface
Mender | A/B with a server to manage a fleet
OSTree | Files with versions, like git; delta downloads
hawkBit | Server only; works with RAUC and SWUpdate

: Update tools {#tbl-updates}

Choose one of them; writing your own is an excellent way to discover, one after the other, all the cases they already handle. Deploy progressively, first to 1% of the devices.

## Vulnerabilities and regulation {#sec-cra}

A system contains two hundred projects; new vulnerabilities (CVE) appear each week. You need:

1. An exact inventory, the [SBOM]{.idx} (*software bill of materials*), in the SPDX or CycloneDX format. Yocto (`create-spdx`) and Buildroot (`make show-info`, `pkg-stats`, `legal-info`) produce the data.
2. A regular comparison with the databases.
3. A sorting: is the vulnerable code compiled, reachable?
4. A way to deliver the correction.

In the European Union, the [Cyber Resilience Act]{.idx} (Regulation 2024/2847) makes this mandatory for products with digital elements. The obligation to report actively exploited vulnerabilities applies from September 11, 2026, and the other obligations from December 11, 2027: design without known exploitable vulnerabilities, security updates during a support period, documentation including an SBOM. This paragraph
is not legal advice.

::: exercises
1. In [lab 10](#lab-10), sign with a second key that U-Boot does not know. What is displayed?
2. Add dm-verity to the SquashFS of lab 09, with the hash in the kernel command line of the signed FIT image. Change one byte of the disk.
3. Draw the partitions of an A/B system on a 256 MB NAND with UBI. What exists once, what exists twice?
:::
