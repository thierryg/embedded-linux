# Hardware Barriers: MMU, TrustZone, and OP-TEE {#ch-barriers}

Software can only defend itself if the hardware enforces the rules. This chapter goes from the page of memory, which protects one process from another, to the *secure world*, which protects a few secrets from the kernel itself.

## The memory management unit {#sec-mmu}

Each process has its own addresses. The [MMU]{.idx} translates them, page by page, and each page has attributes: readable, writable, executable, accessible to the user level. The protection therefore has the granularity of a **page** (4 KiB, sometimes 16 or 64), never of a byte.

```{.c include="21-security/pages.c" snippet="protect"}
```

```
page size: 4096 bytes
byte 0                             refused by the MMU
byte 1025, after the 1024 asked    refused by the MMU
first byte of the next page        allowed
read-only page: read               allowed
read-only page: write              refused by the MMU
data page: execute                 refused by the MMU
```

1024 bytes were requested; the whole page became inaccessible. The refusal arrives as an exception; the kernel sends `SIGSEGV`.

### What the kernel does with it {#sec-mmu-hardening}

- **W^X**: a page is writable or executable, never both. Injected data cannot be executed: attackers answered with fragments of existing code (*return-oriented programming*).
- **ASLR**: the addresses change at each execution (`kernel.randomize_va_space=2`, programs compiled with `-fPIE`), so that these fragments are difficult to find. KASLR does the same for the kernel (`CONFIG_RANDOMIZE_BASE`), and needs a random seed supplied by the boot loader in `/chosen/kaslr-seed`.
- **The kernel does not touch the memory of the user by accident**: SMEP and SMAP on x86, PXN and PAN on ARM. Any access must go through `copy_from_user()`, which opens the door for a moment.
- **Control flow**: on ARM, PAC signs the return addresses (ARMv8.3), BTI restricts the destinations of jumps (ARMv8.5); on x86, CET. GCC: `-mbranch-protection=standard`, without effect on an older core.
- **MTE** (ARMv8.5) gives a color to each block of 16 bytes and detects overflows and use after `free`.

Which attributes does a program have? `/proc/<pid>/maps`; and `checksec` gives a summary of the protections of a binary. The page `Kernel Self Protection Project` and the tool `kernel-hardening-checker` compare a kernel configuration with the recommendations.

## The devices also access memory {#sec-iommu}

A DMA controller, a graphics processor, or a PCIe card reads the RAM without going through the MMU of the core. An [IOMMU]{.idx} (SMMU on ARM) gives each device its own translation. Without it, a compromised Wi-Fi firmware connected by PCIe can read the kernel. Its presence and activation are to be checked for each SoC (`CONFIG_ARM_SMMU*`, the property `iommus`).

## TrustZone {#sec-trustzone}

What if the kernel itself is compromised? Millions of lines, drivers of variable quality: it is a reasonable hypothesis. [TrustZone]{.idx} divides the processor into two *worlds*. An additional signal, the [NS bit]{.idx} (*non-secure*), accompanies each access on the bus. The memory controllers and the peripherals compare it with their configuration: a region declared secure is invisible from the normal world, even for the kernel, and even for the DMA of an ordinary device.

![The two worlds of a Cortex-A](figures/ch27-worlds.pdf){#fig-worlds width=95%}

- The same core executes one world, then the other. The change goes only through the monitor, at EL3, by the instruction `smc`.
- The caches and the TLB carry the NS bit too: no need to empty them at each change.
- An interrupt can be reserved for the secure world.
- What is secure is decided by the *firmware*, at boot: TZASC or equivalent for the DRAM, a peripheral firewall for the devices. TrustZone that nobody has configured protects nothing.

ARMv9 adds other worlds (*Realm*, for confidential virtual machines). The Cortex-M33 and M55 have **TrustZone-M**, defined by ARMv8-M: the same name and the same idea, but a different mechanism, where the world depends on the address executed, without a monitor. The Cortex-M3, M4 and M7 (ARMv7-M) have only an MPU.

What TrustZone does not do: it does not encrypt the external DRAM (an attacker with a probe can read it, unless the SoC encrypts it), it does not protect against errors in the secure code, and it shares the core, therefore the side channels of the caches.

## OP-TEE {#sec-optee}

A *trusted execution environment* (TEE) is a small system in the secure world. [OP-TEE]{.idx} is the free implementation, started by TF-A as BL32, with GlobalPlatform interfaces: a program for OP-TEE can be carried to another TEE.

- **OP-TEE OS**, at secure EL1: a few hundred kilobytes; memory, threads, cryptography, isolation of the applications.
- **Trusted applications** (TA), at secure EL0, each identified by a UUID.
- In Linux: the driver (`CONFIG_TEE`, `CONFIG_OPTEE`, devices `/dev/tee0` and `/dev/teepriv0`), the library `libteec`, and the service `tee-supplicant`, which reads the files requested by the secure world.

```{.seq caption="An application asks a trusted application for a signature" #fig-optee}
participants: Application, Linux (EL1), TF-A (EL3), OP-TEE + TA
Application -> Linux (EL1): TEEC_InvokeCommand: ioctl on /dev/tee0
Linux (EL1) -> TF-A (EL3): smc
TF-A (EL3) -> OP-TEE + TA: change of world
OP-TEE + TA: checks the parameters, signs with a key that Linux never sees
OP-TEE + TA -> TF-A (EL3): result
TF-A (EL3) -> Linux (EL1): return to the normal world
Linux (EL1) --> Application: signature
```

OP-TEE has no scheduler of its own: a call uses the time of the Linux thread that made it. An interrupt for Linux makes it return to the normal world, which resumes the call afterwards.

### A trusted application {#sec-ta}

A TA is a set of entry points. The parameters come from an untrusted world, thus their types are checked first:

```c
TEE_Result TA_InvokeCommandEntryPoint(void *session, uint32_t cmd,
				      uint32_t types, TEE_Param p[4])
{
	const uint32_t expected = TEE_PARAM_TYPES(TEE_PARAM_TYPE_VALUE_INOUT,
			TEE_PARAM_TYPE_NONE, TEE_PARAM_TYPE_NONE, TEE_PARAM_TYPE_NONE);

	if (types != expected)			/* never forget this test */
		return TEE_ERROR_BAD_PARAMETERS;
	switch (cmd) {
	case TA_CMD_INCREMENT:
		p[0].value.a++;
		return TEE_SUCCESS;
	default:
		return TEE_ERROR_NOT_SUPPORTED;
	}
}
```

The other side, in Linux:

```c
TEEC_InitializeContext(NULL, &ctx);
TEEC_OpenSession(&ctx, &sess, &uuid, TEEC_LOGIN_PUBLIC, NULL, NULL, &origin);
op.paramTypes = TEEC_PARAM_TYPES(TEEC_VALUE_INOUT, TEEC_NONE, TEEC_NONE, TEEC_NONE);
op.params[0].value.a = 42;
res = TEEC_InvokeCommand(&sess, TA_CMD_INCREMENT, &op, &origin);
```

(These two extracts show the interface; they have not been executed for this book.) The TA is compiled with the development kit exported by OP-TEE, `TA_DEV_KIT_DIR`, and installed as `/lib/optee_armtz/<UUID>.ta`. The file is on the ordinary file system, but it is **signed**, and OP-TEE verifies it. The default key is the one of the repository, *known to everybody*: replacing it (`TA_SIGN_KEY`, `TA_PUBLIC_KEY`) is part of the security of the product.

### Secure storage {#sec-secure-storage}

OP-TEE has no disk. It encrypts its objects with a key derived from a hardware secret of the chip (HUK, *hardware unique key*) and asks `tee-supplicant` to store them, in `/var/lib/tee`: Linux sees only encrypted files. It can delete them, however, or put back an old copy. For protection against this return, the objects are put in the [RPMB]{.idx} area of the eMMC, where each write is authenticated and counted.

Without a driver for the hardware key of the SoC, OP-TEE uses a constant value: everything appears to work, nothing is protected. Check `tee_otp_get_hw_unique_key()` for your platform.

### What to put there {#sec-tee-use}

Few things: keys and the operations that use them, the PIN code, the counters against old versions, a *firmware TPM* (fTPM). Each line added in the secure world is a line that can compromise everything. OP-TEE already supplies a TA that implements PKCS#11 ([chapter 43](#ch-keys)), and the kernel can use it for its *trusted keys*: there is often nothing to write.

## Looking at the levels {#sec-see-levels}

At the start of each stage, the log says where it runs. TF-A at level `LOG_LEVEL=40` prints the entry point and the state (`SPSR`) of the next stage: `0x3c9` is EL2 with interrupts masked, `0x3c5` EL1. In OP-TEE, `CFG_TEE_CORE_LOG_LEVEL=3`. In Linux:

```
# dmesg | grep -E 'CPU: All|psci|optee|SMCCC'
```

`CPU: All CPU(s) started at EL2` means that virtualization is possible.

QEMU reproduces the two worlds: `-machine virt,secure=on`, with TF-A and OP-TEE. The project `OP-TEE/manifest` builds the whole set (`qemu_v8.xml`) and is the best way to learn without a board.

::: exercises
1. In `pages.c`, ask for a mapping both writable and executable, copy a `ret` into it, and execute it. Does it work? And in a service with `MemoryDenyWriteExecute=yes`?
2. Look at `/proc/self/maps` twice. Which addresses changed? What remains fixed in a program compiled with `-no-pie`?
3. Your manufacturer announces a SoC "with TrustZone". Write five questions to ask before believing that your keys are protected.
:::
