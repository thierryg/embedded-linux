# Threats and Cryptography {#ch-crypto}

[Chapter 33](#ch-security) gave the essential measures. This part explains them: what is protected and against whom, which cryptographic objects are used, how the hardware separates programs, how trust goes from the fuses to the last file, where the keys live, how a compromised service is contained, and how all this is maintained for ten years. The two first subjects are in this chapter.

## What does "secure" mean? {#sec-cia}

Three properties are always cited, the *CIA triad*:

- **Confidentiality**: only the authorized persons read;
- **Integrity**: nobody modifies without being detected;
- **Availability**: the service answers.

Two others matter as much for a device: **authenticity** (it really comes from the manufacturer) and **non-repudiation** (the author cannot deny having done it). They can be in conflict: a device that destroys its keys at the first anomaly protects confidentiality and sacrifices availability. A door lock and a pacemaker do not make the same choice.

A few words with an exact meaning:

Term | Meaning | Example
---|---|---
Asset | What has value | The signing key, the customer's Wi-Fi password
Vulnerability | A weakness | A buffer without size check
Threat | What could exploit it | A burglar, a botnet, a competitor
Risk | Probability × impact | What is used to decide priorities
Attack surface | Everything reachable by an attacker | Ports, USB, update file, UART, radio
Mitigation | Reduces the risk without removing the weakness | seccomp around an old parser
Defense in depth | Several independent barriers | The parser is sandboxed *and* the root is read-only

: Vocabulary {#tbl-threat-terms}

## Threat modeling {#sec-threat-model}

Security without a model of the threats consists in protecting what one knows how to protect. The exercise takes one day with the team, a drawing board, and four questions: What are we building? What can go wrong? What do we do about it? Did we do it well?

1. **Draw the data flows**: components, storage, communications, and the *trust boundaries*, where data pass from a less trusted area to a more trusted one. Each crossing deserves a validation.
2. **Go through each element with a list.** The best-known one is [STRIDE]{.idx}:

Letter | Threat | Property attacked | Example on a device
---|---|---|---
S | Spoofing | Authenticity | A false update server
T | Tampering | Integrity | SD card modified on a PC
R | Repudiation | Non-repudiation | "I never opened this door": no log
I | Information disclosure | Confidentiality | Keys read on the flash with a clip
D | Denial of service | Availability | A malformed packet restarts the board
E | Elevation of privilege | Authorization | From the web server to root

: STRIDE {#tbl-stride}

3. **Classify** by probability and impact, and decide for each: reduce, avoid (remove the function), transfer, or accept, *in writing*.
4. **Start again** at each important change.

An [attack tree]{.idx} complements the list: the root is the goal of the attacker, the branches are the ways to reach it, and one gives a cost to the leaves. The cheapest path shows where to work.

![Attack tree: installing a modified firmware](figures/ch27-attack-tree.pdf){#fig-attack-tree width=100%}

Other methods exist for other needs: LINDDUN for privacy, PASTA for an analysis guided by the risks of the business, MITRE ATT&CK and EMB3D as catalogs of techniques really observed.

What makes an embedded device special: the attacker **owns it**. They can open it, connect to the UART and the JTAG, read the flash, observe the power consumption, disturb the power supply at the right moment (*fault injection*), and buy ten more. A secret common to all devices must be considered public after the first one is opened.

## Hash functions {#sec-hash}

A cryptographic [hash]{.idx} reduces any data to a fixed size. It must be impossible in practice to find a message with a given hash (*preimage*), another message with the same hash as a first one (*second preimage*), or any two messages with the same hash (*collision*). One changed character changes half of the bits:

```
$ printf 'Hello Bootlin'  | sha384sum
225577f0860c62703967736fbe897b0c4f08034fbdc5b8dd00257d7ad78bbada97ef8224223cfeb02c3aa38a9f8093e6
$ printf 'Hello Bootlin!' | sha384sum
e0edf6b4ceca151619b3100ec58aa016179380a8a9a609844facb69b1a8e43ab445bdd4c56deb6dc681630fc7d082066
```

Function | Status
---|---
MD5, SHA-1 | Broken for collisions: never for security
SHA-256, SHA-384, SHA-512 | The standard choice; accelerated by most SoCs
SHA-3, SHAKE | Different construction, also good
BLAKE2, BLAKE3 | Fast in software
CRC32 | Not cryptographic: detects accidents, not attackers

: Hash functions {#tbl-hash}

A hash alone proves nothing against an active attacker: whoever modifies the file also modifies the `sha256sum` next to it. The hash must come through a trusted channel, or be protected by a key: a [MAC]{.idx} (HMAC, with a shared secret) or a signature.

A **password** is never hashed with SHA-256, which is too fast: a graphics card tests billions per second. Use a slow function that consumes memory, with a random salt: Argon2id, scrypt, yescrypt (the default of recent distributions).

## Symmetric encryption {#sec-symmetric}

One key, for both sides. AES is the universal choice, with 128 or 256 bits; ChaCha20 is preferable on a processor without AES instructions. AES encrypts *blocks* of 16 bytes; the **mode** says how blocks are linked, and it is there that errors are made.

Mode | Use | Trap
---|---|---
ECB | None | Two equal blocks give two equal results: the image of the penguin remains visible
CBC | Old protocols | No integrity; the padding has been the source of many attacks
CTR | Basis of others | A *flipped bit is a flipped bit*, without error; never reuse the counter
GCM, CCM | Communications (AEAD) | Encrypts **and** authenticates; reusing a nonce destroys everything
XTS | Disks | No integrity: the size does not change

: Modes of AES {#tbl-aes-modes}

Lab 21 shows the trap of CTR: one bit of the encrypted file is changed, and the decryption succeeds without any message:

```
bytes changed after decryption: 1, no error from AES-CTR
Verification failure                       (it is the signature that sees it)
```

The rule is simple: use an [AEAD]{.idx} mode (*authenticated encryption with associated data*), and never invent a construction.

## Asymmetric cryptography {#sec-asymmetric}

Two linked keys: the public one can be known to everybody, the private one never leaves its owner. Two uses, in opposite directions:

- **encrypt** with the *public* key of the recipient: only they can read;
- **sign** with *one's own private* key: everybody can verify.

Algorithm | Keys | Remarks
---|---|---
RSA | 3072 or 4096 bits | Verification very fast; large signatures; use the OAEP padding to encrypt, PSS to sign
ECDSA (P-256, P-384) | 256, 384 bits | Small; a repeated or predictable random number reveals the private key
EdDSA (Ed25519) | 256 bits | Small, deterministic, difficult to misuse
(EC)DH, X25519 | 256 bits | Agreement on a secret, not encryption; authenticates nobody by itself
ML-KEM, ML-DSA, SLH-DSA | 1 to 30 KB | Resist a quantum computer; FIPS 203, 204, 205

: Asymmetric algorithms {#tbl-asym}

RSA encrypts only a message smaller than its key, and slowly. All real systems are *hybrid*: a random key for AES, itself encrypted or negotiated by the asymmetric algorithm. Lab 21 makes the demonstration (`RSA alone: data too large for key size`), then:

```{.sh include="21-security/message.sh" snippet="hybrid"}
```

Speed on a PC (Intel i7-1360P, OpenSSL 3.5, one core, one second per test):

Operation | Result
---|---
AES-256-GCM, 16 KB blocks | 5.9 GB/s
SHA-256, 16 KB blocks | 2.0 GB/s
RSA 4096: sign, verify | 283/s, 17,878/s
ECDSA P-256: sign, verify | 49,094/s, 16,653/s
Ed25519: sign, verify | 32,133/s, 11,258/s

: `openssl speed` on a PC {#tbl-speed}

A Cortex-A53 is much slower, and the ratio changes if the core has the cryptographic extensions: measure on *your* board. For the boot, RSA keeps an advantage: only the verification counts, and it is the fastest.

A hardware accelerator is not always a gain: for small blocks, the time to prepare the DMA is greater than the calculation. Its real interest is sometimes to free the processor, or to use a key that the software cannot read.

**Post-quantum.** A signature made today to verify firmware for fifteen years is concerned. New SoCs begin to verify ML-DSA or LMS in ROM. For communications, the change is already made: the TLS session of our lab negotiated `X25519MLKEM768`, a combination of both types, without any configuration.

**Random numbers.** All of this rests on them. Use `getrandom()`, which waits until the kernel has collected enough entropy; enable the hardware generator (`CONFIG_HW_RANDOM`); never create a key in the first seconds of the first boot with a source that does not block. Thousands of devices have been found with the same RSA key for this reason.

## Certificates and PKI {#sec-pki}

A public key does not say to whom it belongs. An [X.509]{.idx} [certificate]{.idx} is a public key, a name, dates, permitted uses, all signed by an authority (CA). The verifier needs only the certificate of the root.

```{.seq caption="Issuing a certificate, then using it" #fig-pki}
participants: Device, Authority (CA), Client
Device: generates its key pair; the private key never leaves
Device -> Authority (CA): request (CSR): public key + name, signed
Authority (CA): checks the identity of the requester
Authority (CA) --> Device: certificate signed by the CA
Client -> Device: connection
Device --> Client: certificate + proof of possession of the private key
Client: verifies the signature of the CA, the dates, the name, the use
```

Creation of the authority and three certificates in lab 21:

```{.sh include="21-security/pki.sh" snippet="ca"}
```

```{.sh include="21-security/pki.sh" snippet="leaf"}
```

The three profiles are in `pki.cnf`. What they contain is important:

- `basicConstraints = critical, CA:false`: without it, a device could itself issue certificates;
- `extendedKeyUsage`: a client certificate cannot be used as a server. The lab checks that OpenSSL refuses it;
- `subjectAltName`: the name of the server is there. Browsers and libraries have ignored the `CN` for years;
- `copy_extensions = none`: the authority decides on the extensions, not the requester.

In a real PKI, the root stays *off line*, in a safe, and signs only intermediate authorities. Revocation (CRL, OCSP) is difficult for devices: short-lived certificates renewed automatically (EST, ACME) are often simpler.

**The trap of dates.** A board without a battery starts in 1970: all certificates are "not yet valid". Solutions: save the time at shutdown (systemd does it), take the build date as a minimum, obtain the time through an authenticated channel. The verification of the *firmware* generally ignores the dates, on purpose: a product must still start after the expiry of its certificate. RAUC offers `use-bundle-signing-time` for that.

OpenPGP uses another model, without a central authority: each person signs the keys that they have checked (*web of trust*). S/MIME uses X.509.

## TLS {#sec-tls}

[TLS]{.idx} protects a TCP connection. SSL 2 and 3 (Netscape, 1995–1996) and TLS 1.0 and 1.1 are forbidden today; TLS 1.2 is acceptable with AEAD suites; TLS 1.3 (RFC 8446, 2018) is the version to use: fewer options, one exchange less, and everything that was dangerous has been removed (RSA key exchange, CBC, compression, renegotiation).

```{.seq caption="TLS 1.3 handshake with authentication of both sides" #fig-tls}
participants: Client, Server
Client -> Server: ClientHello: suites, groups, ephemeral public key
Server -> Client: ServerHello: choice, ephemeral public key
== from here everything is encrypted ==
Server -> Client: CertificateRequest, Certificate, CertificateVerify, Finished
Client: verifies the certificate and the signature
Client -> Server: Certificate, CertificateVerify, Finished
Client -> Server: application data
Server -> Client: application data
```

The keys come from an ephemeral Diffie-Hellman exchange: whoever steals the private key of the server tomorrow cannot decipher the conversations of yesterday (*forward secrecy*). `CertificateVerify` is a signature of the whole exchange: it proves the possession of the private key and prevents a man in the middle.

```{.sh include="21-security/pki.sh" snippet="tls"}
```

```
Peer signature type: ecdsa_secp256r1_sha256
Negotiated TLS1.3 group: X25519MLKEM768
Verification: OK
New, TLSv1.3, Cipher is TLS_AES_256_GCM_SHA384
```

The most frequent errors in products are not in the protocol:

- the verification is disabled "for the tests" and stays so (`-k`, `SSL_VERIFY_NONE`);
- the chain is verified, but not the **name**: any valid certificate is accepted. In OpenSSL: `SSL_set1_host()`; with `openssl s_client`: `-verify_hostname`;
- without `-verify_return_error`, `s_client` displays the error and continues;
- all devices have the same private key.

For a device that connects to its own server, do not use the hundreds of authorities of the system: only yours, with a second one in reserve.

OpenSSL 3 has replaced the *engines* with *providers*; OpenSSL 4.0 (April 2026) removed the engines. A guide that uses `-engine pkcs11` must be adapted with `pkcs11-provider` ([section](#sec-pkcs11)).

::: exercises
1. Do the threat modeling of a connected thermostat in one page: a drawing, the trust boundaries, one threat per letter of STRIDE, and a decision for each.
2. Give a cost in days and in euros to each leaf of the attack tree for your product. What is the cheapest path?
3. In `pki.sh`, connect with `-servername other.lab -verify_hostname other.lab`. What happens? And without these options?
4. Compare the speed of `openssl speed -evp aes-256-gcm` and `-evp chacha20-poly1305` on your board.
:::
