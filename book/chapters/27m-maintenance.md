# Vulnerabilities, Regulation, and Updates in the Field {#ch-maintenance}

A product image contains several hundred free components. New vulnerabilities are published in them every day, and the law now requires the manufacturer to follow them. This chapter describes the vocabulary, the obligations, the tools that compare an image with the public databases, and the deployment of the correction.

## The vocabulary {#sec-cve}

Acronym | What it is | Example
---|---|---
[CWE]{.idx} | A *type* of weakness | CWE-125, out-of-bounds read
[CVE]{.idx} | *One* vulnerability in one product | CVE-2021-42380 (BusyBox, `awk`)
[CVSS]{.idx} | Severity from 0 to 10, with its vector | `CVSS:4.0/AV:N/AC:L/…`
[EPSS]{.idx} | *Exploit Prediction Scoring System*: probability of exploitation in the next 30 days | 0.02
KEV | List of vulnerabilities really exploited (CISA) | —
[CPE]{.idx} | Name of a product, 11 fields after `cpe:2.3` | `cpe:2.3:a:busybox:` `busybox:1.36.1:*:…`
PURL | Another name, by origin of the package | `pkg:generic/busybox@1.36.1`

: Vulnerabilities: who names what {#tbl-cve-terms}

A CVE number is assigned by a *CNA* (CVE Numbering Authority): a manufacturer, a project, or MITRE. Since February 2024, **the Linux kernel is its own CNA**, and assigns a number to nearly every correction that could have an effect on security: dozens per week. Treating them one by one is not possible; the only realistic answer is to follow the stable branch, or to filter by the options really compiled.

The databases: the CVE List (reference, in a git repository), the NVD of NIST (adds CVSS and CPE; since 2024 with large delays), the EUVD of ENISA (since 2025), OSV and GitHub Advisories (by package). They contradict each other: version ranges wrong, CPE missing. A tool that uses only one of them misses vulnerabilities.

**The CVSS score is not the risk of your product.** It describes the worst case, for everybody. A 9.8 in a function that you do not compile is worth zero; a 5.5 in the parser of your update file can be urgent. Decide with: is the code present? reachable, and by whom? exploited elsewhere (KEV, EPSS)?

## The regulation {#sec-cra-detail}

[Section](#sec-cra) introduces the European [Cyber Resilience Act]{.idx}, Regulation (EU) 2024/2847, adopted by the Council on October 10, 2024 and in force since December 10, 2024. Its calendar:

Date | What applies
---|---
June 11, 2026 | Rules for conformity assessment bodies
September 11, 2026 | **Reporting** to the authorities (CSIRT and ENISA): exploited vulnerabilities and severe incidents
December 11, 2027 | Everything else: a non-compliant product can no longer be sold

: Calendar of the CRA {#tbl-cra}

The reporting obligations are therefore already in force: an early warning within 24 hours after becoming aware of an actively exploited vulnerability, a notification within 72 hours, a final report within 14 days after a correction is available. They also concern products placed on the market earlier.

The obligations of the manufacturer that concern the development team:

- a risk assessment, kept with the technical documentation;
- secure default configuration, updates that are separable from new functions when possible;
- no *known exploitable vulnerability* at the time of sale;
- a software bill of materials, at least for the top-level dependencies;
- free security updates during the **support period**: five years at least, unless the product is expected to be used for less time; the end date is announced at the purchase;
- a policy and a contact address for reports.

Standards help to demonstrate conformity: ISO 27001 (organization), Common Criteria (evaluated products), the FIPS publications of NIST (cryptography: 140-3 for modules), and the harmonized standards of the CRA in preparation at CEN, CENELEC and ETSI.

Other texts can be added: the delegated act of the radio equipment directive (RED, EN 18031, since August 2025), NIS2 for the operators, UN R155 for vehicles, IEC 62443 for industry. This section is a technical introduction, not a legal opinion.

## The software bill of materials {#sec-sbom}

An [SBOM]{.idx} is the list of what is in the image: name, version, origin, license, relations. Its first use is to answer in one minute the question "are we affected by the vulnerability announced this morning?", for *each version delivered*.

Property | [SPDX]{.idx} | [CycloneDX]{.idx}
---|---|---
Body | Linux Foundation, ISO/IEC 5962 (version 2.2.1) | OWASP, ECMA-424
Current versions | 2.3, 3.0 | 1.7
Origin | Licenses | Vulnerabilities
Produced by | Yocto (`create-spdx`, by default) | Buildroot (`utils/generate-cyclonedx`)

: Two formats {#tbl-sbom}

```
$ make show-info | utils/generate-cyclonedx > sbom.cdx.json              # Buildroot
$ ls tmp/deploy/images/<machine>/*.spdx.json                             # Yocto
$ jq -r '.components[] | "\(.name) \(.version)"' sbom.cdx.json | sort
```

The SBOM must be produced by the *build system*, which knows the exact version and the patches applied. A scanner that examines the finished image guesses: it does not see a static library, and does not know that the vulnerability was corrected by a patch.

What it does not contain if you do not add it: your own applications and their dependencies, binary files from manufacturers, the firmware of the microcontroller and of the radio, TF-A and OP-TEE.

### VEX: "we are not affected" {#sec-vex}

Compared with the databases, an SBOM gives hundreds of lines, most of them without object. [VEX]{.idx} (*Vulnerability Exploitability eXchange*) records the analysis, so that it is done only once and can be transmitted to the customer: *not affected* (with the reason: component not present, code not reachable…), *affected*, *fixed*, *under investigation*. Formats: OpenVEX, CSAF, or inside CycloneDX.

In Buildroot: `LIBFOO_IGNORE_CVES += CVE-2026-1234`, with the reason as a comment above. In Yocto, in the recipe or a `.bbappend`:

```
CVE_STATUS[CVE-2026-1234] = "not-applicable-config: the ftp server is not compiled"
```

A patch whose file name or header contains `CVE: CVE-2026-1234` is recognized as a correction.

### The tools {#sec-cve-tools}

Tool | Input | Remark
---|---|---
`make pkg-stats` | Buildroot | HTML page, with versions and CVE
[sbom-cve-check]{.idx} | SPDX 2.2, 3.0 | From Bootlin; official tool since Yocto 6.0, replaces `cve-check`; uses NVD and the CVE List
VulnScout | SPDX, CycloneDX | Savoir-faire Linux; local web interface
Dependency-Track | CycloneDX | OWASP; server for a whole range of products
Grype, Trivy, osv-scanner | Image, packages, SBOM | Good for Debian, containers, languages

: Compare an SBOM with the databases {#tbl-cve-tools}

```
$ pip install sbom-cve-check[extra]
$ sbom-cve-check --help
```

The analysis is separate from the build: run it **every night on the SBOMs of all versions in service**, not only at the time of a new build, and send only the *differences* with the day before. A daily list of 300 lines is not read by anybody.

## Choosing versions that can be maintained {#sec-lts}

The cost of a correction depends on the distance between your version and a maintained version. On a maintained branch, it is an update of the third digit; ten years behind, it is a rewrite of the patch, without anybody to review it.

Project | Support | State in December 2026
---|---|---
Linux LTS | 2 years at least, often extended | 6.18 and 6.12 until December 2028; 6.6 and 6.1 until December 2027; 5.15 and 5.10 have just ended
Linux CIP (*Civil Infrastructure Platform*) | 10 years for certain versions | "SLTS" branches, reduced scope
Yocto LTS | 4 years | 6.0 *wrynose* (April 2030), 5.0 *scarthgap* (April 2028)
Buildroot LTS | 3 years since 2025.02 | One per year, in February
Debian | 3 years, then 2 of LTS | —
OpenSSL LTS | 5 years | 3.5 until April 2030; **4.0 is not an LTS** (May 2027)

: Support of the main components {#tbl-support}

Linux 7.3, used in the labs of this book, is a *stable* version, not an LTS: good for learning, but a product takes 6.18.

A strategy that works for a ten-year product: remain near the mainline kernel (few patches, all submitted: [chapter 23](#ch-bsp)), take *all* the stable updates of the branch, change branch every two years at a planned date, and automate the tests on real boards (LAVA, labgrid), because it is the lack of tests which makes updates frightening.

## A/B updates, in detail {#sec-ab-detail}

[Section](#sec-updates) gives the principle: two copies, the update is written in the one that is not running, and a counter brings back the old one if the new one does not work. Here is its implementation with RAUC and U-Boot.

### Partitions and slots {#sec-ab-slots}

What must be doubled: the root, the kernel and its device tree (in the root, or beside it), the hash tree. What remains single: the **data**, and often the first loader, unless the ROM knows how to choose between two copies (`fsbl1`/`fsbl2`, the two boot partitions of the eMMC).

The data are shared by the two versions: after a return, the *old* application must be able to read the files written by the new one. It is the most forgotten problem of A/B updates: number the format, keep the old one until the validation.

```ini
# /etc/rauc/system.conf
[system]
compatible=lab-board
bootloader=uboot
bundle-formats=-plain

[keyring]
path=ca.crt
check-purpose=codesign
use-bundle-signing-time=true

[slot.rootfs.0]
device=/dev/mmcblk0p2
type=raw
bootname=A

[slot.rootfs.1]
device=/dev/mmcblk0p3
type=raw
bootname=B
```

### The bundle {#sec-ab-bundle}

An update is a signed file, a *bundle*. In lab 21:

```{.sh include="21-security/bundle.sh" snippet="manifest"}
```

`compatible` prevents the installation of the firmware of another product. The `verity` format protects the content by a hash tree: only the manifest is signed, and each block is verified when it is read, which allows a direct installation from an HTTPS server without intermediate storage; `crypt` adds encryption. The lab also verifies the refusal of a bundle signed by another key:

```
forged bundle refused: signature verification failed: Verify error: self-signed certificate
```

`check-purpose=codesign` requires a certificate made for signing code. Without this line, RAUC 1.13 refuses our certificate with *unsuitable certificate purpose*, because by default it expects the usage of S/MIME: a good example of a security error that must be understood, and not bypassed.

```
# rauc install update.raucb
# rauc status
```

### U-Boot chooses {#sec-ab-uboot}

RAUC and U-Boot communicate by three variables: `BOOT_ORDER`, `BOOT_A_LEFT`, `BOOT_B_LEFT`. This script starts the first slot of the list that still has attempts:

```
test -n "${BOOT_ORDER}"  || setenv BOOT_ORDER "A B"
test -n "${BOOT_A_LEFT}" || setenv BOOT_A_LEFT 3
test -n "${BOOT_B_LEFT}" || setenv BOOT_B_LEFT 3
setenv slot
for s in ${BOOT_ORDER}; do
  if test "x${slot}" = "x"; then
    if test "x${s}" = "xA" && test ${BOOT_A_LEFT} -gt 0; then
      setexpr BOOT_A_LEFT ${BOOT_A_LEFT} - 1; setenv slot A; setenv part 2
    fi
    if test "x${s}" = "xB" && test ${BOOT_B_LEFT} -gt 0; then
      setexpr BOOT_B_LEFT ${BOOT_B_LEFT} - 1; setenv slot B; setenv part 3
    fi
  fi
done
if test -n "${slot}"; then
  saveenv
  setenv bootargs "${bootargs_base} root=/dev/mmcblk0p${part} rauc.slot=${slot}"
  load mmc 0:${part} ${loadaddr} /boot/fitImage && bootm ${loadaddr}
else
  setenv BOOT_A_LEFT 3; setenv BOOT_B_LEFT 3; saveenv
fi
reset
```

`${BOOT_ORDER}` must not be between quotes in the `for`. The old command parser of U-Boot separates the words even between quotes, but the modern one (`CONFIG_HUSH_MODERN_PARSER`) follows the rules of an ordinary shell: the loop then has a single turn, with the value `A B`, and no slot is chosen. The selection of the slot was tested with both parsers in the *sandbox* version of U-Boot 2026.10, which runs on a PC; the loading of the image was not. U-Boot also has a ready-made implementation, `CONFIG_BOOTMETH_RAUC`.

With secure boot, the environment is a door ([section](#sec-sb-around)): authorize the writing of only these three variables, with `CONFIG_ENV_WRITEABLE_LIST`.

### Validation {#sec-ab-validate}

```{.seq caption="Life of an update" #fig-ab-life}
participants: Server, Device, U-Boot, New system
Server -> Device: signed bundle
Device: verifies signature, compatibility, version
Device -> U-Boot: writes slot B; BOOT_ORDER="B A", B_LEFT=3
Device -> U-Boot: restart
U-Boot -> New system: B_LEFT=2, starts B, watchdog armed
New system: tests: services, sensors, contact with the server
New system -> U-Boot: rauc status mark-good: B_LEFT=3
New system -> Server: version installed
```

The watchdog must be started **by U-Boot** and never stopped until the application takes over: without it, a kernel that freezes stays frozen, and the counter does not decrease.

`rauc status mark-good` placed in an init script "at the end of the boot" validates any system that boots. The test must include what allows the *next* update: network, server, and disk space.

### SWUpdate, and others {#sec-swupdate}

[SWUpdate]{.idx} describes the update in a file `sw-description` (libconfig or JSON syntax), in a signed cpio archive:

```
software = {
  version = "2026.12.1";
  hardware-compatibility: [ "1.0", "1.2" ];
  stable = {
    copy1 = { images: ({ filename = "rootfs.squashfs";
                         device = "/dev/mmcblk0p2"; sha256 = "…"; }); };
    copy2 = { images: ({ filename = "rootfs.squashfs";
                         device = "/dev/mmcblk0p3"; sha256 = "…"; }); };
  };
}
```

It installs almost everything (raw, UBI, files, firmware of a microcontroller, Lua scripts), and has a web server for local updates. RAUC is more limited and more guided. Both know [hawkBit]{.idx} (Eclipse), the server that deploys by groups: 1% of the devices, then 10%, then all, with an automatic stop if errors increase. Mender supplies the client and the server. On the Raspberry Pi, the *tryboot* mechanism of the firmware plays the role of the U-Boot script, with `autoboot.txt`.

## Before delivery {#sec-delivery-checklist}

- The threat model is written, dated, and its accepted risks are signed.
- An unsigned image, a mixed image, an old image: refused, by an automatic test.
- Consoles, JTAG, and recovery mode closed or protected; development keys refused.
- No service listening without a reason; each one with its user and its restrictions.
- SBOM archived with each version; nightly analysis; somebody receives the result.
- An update interrupted twenty times by a power cut: the device still starts.
- Return to the old version tested *with the data of the new one*.
- Security contact published, and the procedure of 24 hours known by the persons concerned.
- Signing keys: two places, two persons, and restoration tested.

::: exercises
1. Produce the SBOM of the Buildroot image of [lab 18](#lab-18). Which components of your image are missing from it?
2. Choose a CVE of BusyBox, and decide whether this image is affected. Write the justification in the form of a VEX statement.
3. Add to `bundle.sh` a second image (the kernel), and check that a change of one byte of the bundle is detected.
4. Simulate U-Boot's script with a shell script and three variables, and test all the cases, including the exhaustion of both slots.
:::
