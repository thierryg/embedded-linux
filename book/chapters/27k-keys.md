# Keys, Secure Elements, and Measured Boot {#ch-keys}

Encryption transforms the problem of protecting data into the problem of protecting a key. This chapter follows the keys: those of the manufacturer, in the office and on the build server; those of the device, in a TPM, a secure element or OP-TEE; and the use of the same hardware to *prove* what was started.

## The life of a key {#sec-key-life}

Creation, storage, use, rotation, revocation, destruction: each step must be decided in advance. Make a list of all the keys of the product; there are more of them than expected:

Key | Who has it | If it is lost | If it is stolen
---|---|---|---
Boot ROM (SRK) | Safe, HSM | No more update of the boot loader | The whole chain falls, for ever
FIT, updates | HSM of the build server | Return by another key | Change of key by an update
Root of the PKI | Off line | No new certificates | False devices, false servers
Identity of the device | The device | One device to return | One device to revoke
Data encryption | The device | Data lost | The data of one device
Modules of the kernel | Destroyed after the build | Nothing: a new one per build | Modules for one version

: Inventory of keys {#tbl-keys}

Three rules: a **different key per use**; development keys different from production keys, and **refused** by production devices; no key in a git repository, even a private one, because the history keeps it.

## HSM and PKCS#11 {#sec-pkcs11}

An [HSM]{.idx} (*hardware security module*) creates keys and uses them, but does not give them. A signature is requested; the key does not leave. From a network box at 20,000 euros to a USB token at 50, all speak [PKCS#11]{.idx}, also called *Cryptoki*: a C interface, in a dynamic library supplied by the manufacturer. Vocabulary: a *slot* contains a *token*; the *SO* (security officer) initializes it; the *user* uses it with a PIN; the *objects* have attributes: `CKA_SENSITIVE` (never in clear), `CKA_EXTRACTABLE`, `CKA_SIGN`, `CKA_ALLOWED_MECHANISMS`.

SoftHSM implements this interface in a file: no security, but the same commands. This is lab 21:

```{.sh include="21-security/hsm.sh" snippet="token"}
```

```
Private Key Object; RSA
  label:      release
  Access:     sensitive, always sensitive, never extractable, local
  Allowed mechanisms: SHA256-RSA-PKCS,SHA256-RSA-PKCS-PSS
```

`local` and `never extractable` prove that the key was born in the token. A key imported with `--write-object` was somewhere else before, and copies of it may exist.

```{.sh include="21-security/hsm.sh" snippet="use"}
```

The restriction of the mechanisms works: a signature with MD5 is refused with `CKR_MECHANISM_INVALID`. Without this list, whoever obtains the PIN can have a weak hash signed.

The same commands are used with OP-TEE on the board, by changing the module, which gives a "HSM" to a board without an additional chip:

```
# pkcs11-tool --module /usr/lib/libckteec.so.0 --list-slots
```

### Using it from the build {#sec-hsm-build}

Tool | Reference to the key
---|---
OpenSSL 3 | `-provider pkcs11 -provider default -key 'pkcs11:token=lab;object=release'` with `pkcs11-provider`
`mkimage` | `-N pkcs11 -k "pkcs11:token=…"` (OpenSSL engine; follow the state of the providers in your version)
RAUC | `--key='pkcs11:…'`
Kernel modules | `CONFIG_MODULE_SIG_KEY="pkcs11:…"`
SPSDK (NXP) | A *signature provider* in the field `signer`

: Signing with a key in an HSM {#tbl-hsm-tools}

The server that builds must not be able to sign whatever it wants: a separate signing service, which receives a request, checks its origin, keeps a log, and requires two persons for a production release, limits the damage of a compromised build server.

## In the device {#sec-device-keys}

Solution | Protects against | Does not protect against
---|---|---
File, mode 0600 | Other users | Root, a flash reader
Key in fuses, readable | Copy of the flash | Root
Key in fuses, usable only by the cryptographic engine | Root: it can use it, not take it away | Physical attacks on the SoC
OP-TEE with HUK | The same, with rules of use | A defect of the secure world
TPM 2.0 | The same, and tied to the state of the boot | A probe on the bus if the session is not encrypted
Secure element (SE050, ATECC608, OPTIGA) | Physical attacks, certified | Its use by a compromised system

: Where to put the key of a device {#tbl-device-keys}

Even the best component does not prevent an attacker who controls the system from *asking* for signatures. It prevents them from taking away the key and continuing elsewhere.

**Provisioning** is the most delicate moment: the ideal is that the key is born in the device, which gives only a certificate request (CSR). The factory never sees a secret, and the list of the certificates issued is the list of the devices really produced.

## The keys in the kernel {#sec-keyring}

The kernel has its own keyrings (`CONFIG_KEYS`, tool `keyctl`): a key is an object with a type, an owner, permissions, an expiry date. The program that uses `dm-crypt` or `fscrypt` gives the *name* of the key, not its value.

Type | Content
---|---
`user`, `logon` | Supplied by user space; `logon` cannot be read again
`trusted` | Random, created and sealed by hardware; user space sees only the encrypted *blob*
`encrypted` | Random, encrypted by another key (`trusted` or `user`)
`asymmetric` | Certificates: `.builtin_trusted_keys`, `.secondary_trusted_keys`, `.ima`

: Types of keys {#tbl-keyring}

A `trusted` key needs a source of trust: TPM, TEE (OP-TEE), CAAM and DCP (i.MX6, 7, 8M), or the PowerVM keystore. The ELE of the i.MX93 is not in this list in Linux 7.3.

```
# keyctl add trusted disk "new 32" @u              # created and sealed by the hardware
# keyctl pipe $(keyctl search @u trusted disk) > /data/disk.blob
      ... at the next boot
# keyctl add trusted disk "load $(cat /data/disk.blob)" @u
# dmsetup create data --table "0 $(blockdev --getsz /dev/mmcblk0p4) crypt \
      aes-xts-plain64 :32:trusted:disk 0 /dev/mmcblk0p4 0"
```

The *blob* is useless on another device. LUKS cannot contain such a key directly; `cryptsetup` accepts a key from the keyring for a "plain" device, and `systemd-cryptenroll` seals a LUKS key with a TPM.

## The TPM {#sec-tpm}

A [TPM]{.idx} 2.0 (*Trusted Platform Module*) is a standardized component: a chip on SPI or I²C for one or two euros, or a *firmware TPM* in OP-TEE. It creates keys, signs, supplies random numbers, has non-volatile counters, and above all registers, the PCR.

The [PCR]{.idx} cannot be written, only *extended*:

$$\text{PCR}_{new} = H(\text{PCR}_{old} \,\|\, \text{measurement})$$

The final value depends on all the measurements and on their order; there is no way back except by a restart (a few registers, 16 and 23, can be reset by software for tests and applications).

```
# tpm2_pcrread sha256:0,1,7,8,9
# tpm2_getrandom --hex 16
```

In Linux: `CONFIG_TCG_TPM`, `CONFIG_TCG_TIS_SPI`, a node of the device tree (`compatible = "infineon,slb9670", "tcg,tpm_tis-spi"`), and `/dev/tpmrm0` (with the resource manager). `swtpm` simulates one for QEMU.

## Measured boot {#sec-measured-boot}

Secure boot *refuses*; [measured boot]{.idx} *notes*. Each stage computes the hash of the next, extends a PCR with it, adds a line to a log, and starts it whatever it is. No decision is taken at that time. It is used later in two ways:

- **Sealing**: the TPM gives a secret only if the PCRs have the expected value. A modified kernel starts, but the disk remains closed.
- **Attestation**: the TPM signs the PCRs and a random number from a server, which decides whether to trust this device.

```{.seq caption="Remote attestation" #fig-attestation}
participants: Server, Device, TPM
Server -> Device: random number (nonce)
Device -> TPM: quote: PCR 0-9, nonce
TPM --> Device: signature by the attestation key
Device -> Server: signature + log of the measurements
Server: signature valid? nonce fresh? log consistent with the PCRs?
Server: are the hashes of the log those of a known version?
Server -> Device: access granted, or refused
```

U-Boot has `CONFIG_MEASURED_BOOT` and TF-A `MEASURED_BOOT=1`; the log is given to Linux through the device tree or the ACPI tables, and is read in `/sys/kernel/security/tpm0/binary_bios_measurements`.

The difficulty is the update: a new kernel has new measurements, and the sealed secret no longer opens. Either the secret is sealed again in advance for the future values, or the policy is a signature (`PolicyAuthorize`): "any set of PCRs signed by the manufacturer". Without this, the first update makes the data of all customers inaccessible.

The first stage measures itself, or is measured by the ROM: if it can lie, nothing after it has any value. Measured boot therefore *completes* secure boot.

## IMA and EVM {#sec-ima}

[IMA]{.idx} (*Integrity Measurement Architecture*) continues the measurement in the running system: at the opening of each file concerned by the policy, the kernel computes its hash.

- *Measurement*: the hash is added to a list and extends PCR 10.
- *Appraisal*: the hash or the signature is compared with that of the extended attribute `security.ima`; opening is refused if it is different.
- *Audit*: the hash is written in the log.

```
$ evmctl ima_sign --key privkey_ima.pem usr/bin/application
ima_appraise=enforce ima_policy=appraise_tcb        (kernel command line)
# head -3 /sys/kernel/security/ima/ascii_runtime_measurements
```

A simple hash in `security.ima` protects only against accidents: an attacker with a flash programmer computes it again. The file must be *signed*, or the attributes protected by [EVM]{.idx} (*Extended Verification Module*), which keeps in `security.evm` an HMAC (with a `trusted` key) or a signature of all the security attributes: IMA, SELinux, capabilities, owner, mode.

`ima_appraise=fix` (to label the files the first time) and `log` must not remain possible in production: disable `CONFIG_IMA_APPRAISE_BOOTPARAM`.

Property | dm-verity | IMA/EVM
---|---|---
Unit | Block | File
File system | Read-only | Can be writable
Detects a file added or deleted | Yes | No
Setup | Simple | Policy and labels to maintain
Cost | At each reading of a block | At the first opening

: dm-verity or IMA {#tbl-verity-ima}

For a product with a fixed image, dm-verity is simpler and stronger. IMA is useful for attestation, and for systems whose files change.

::: exercises
1. Fill in the inventory of the keys for your product. Which are on a developer's computer today?
2. In `hsm.sh`, remove `--allowed-mechanisms`: which signatures become possible?
3. Start QEMU with `swtpm` and extend PCR 16 twice with the same value. Check the result with `sha256sum`.
4. Describe an update of the kernel on a device whose disk is sealed on the PCRs, including the case of a return to the old version.
:::
