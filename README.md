# Embedded Linux

A practical reference on embedded Linux: a book ([embedded-linux.pdf](embedded-linux.pdf),
Markdown sources in `book/`) and twenty-three labs. Every lab runs without a board, in QEMU or on the PC.

It translates, corrects, updates and extends French training documents, kept in `book/orig/`, and
integrates the courses *Embedded Linux system development* and *Embedded Linux security* of
[Bootlin](https://bootlin.com/docs/) (December 2026), put by the reader in `book/other/` (not in git).

| Component | Version |
|---|---|
| Linux | 7.3.11 |
| uClibc-ng | 1.0.60 |
| BusyBox | 1.38.0 |
| Buildroot | 2026.11 |
| U-Boot | 2026.10 |

## Quick start

```sh
make deps       # install the packages (Debian, Ubuntu, Mint, Fedora, Red Hat, Gentoo)
make            # build the PDF
make labs       # build the virtual board and test the labs
make help       # everything else
```

The labs also run in a container that leaves the machine unchanged: see [labs/README.md](labs/README.md).

## Layout

| Path | Content |
|---|---|
| `embedded-linux.pdf` | the book |
| `book/chapters/*.md` | its sources |
| `book/figures/*.dot` | diagrams (Graphviz); sequence diagrams are in the text |
| `book/orig/` | the original documents |
| `book/other/` | the courses of Bootlin, not in git: download them from <https://bootlin.com/docs/> |
| `labs/` | the labs, with their documented sources |
| `examples/` | configurations and QEMU command of the 2010 course, unchanged |
| `cache/` | archives of the sources, to build without a network (not in git, see its README) |
| `scripts/build_pdf.py` | Markdown to PDF, in Python 3 |
| `scripts/check_docs.py` | checks that every source is documented |
| `scripts/check_book.py` | checks the code blocks and the web addresses of the book |
| `scripts/update_cache.sh` | copies the downloaded archives into `cache/` |
| `scripts/install-deps.sh` | installs the packages (`--dry-run` to look first) |

## Table of contents

<!-- toc:begin -->

- [Preface](book/chapters/00-preface.md)
  - Where it comes from
  - Versions
  - The labs
  - Conventions
  - License

### Foundations

- **1.** [What Is Embedded Linux?](book/chapters/01-introduction.md)
  - The constraints of embedded systems
  - What Linux requires
  - Why choose Linux
  - Ready-made, commercial, or your own?
  - A short history
- **2.** [The Hardware](book/chapters/02-hardware.md)
  - Processor architectures
  - The Arm family
  - The system on chip
  - Memories
  - Buses
  - Working on a board
- **3.** [The Development Environment](book/chapters/03-environment.md)
  - Host and target
  - The packages
  - QEMU: a board made of software
  - The manual pages

### From Reset to the Kernel

- **4.** [Cross-Compilation and Toolchains](book/chapters/04-toolchains.md)
  - What is in a toolchain
  - Getting a toolchain
  - Using it
  - Cross-compiling an existing project
- **5.** [C Libraries](book/chapters/05-libc.md)
  - The candidates
  - Measured sizes
  - How to choose
  - Detecting the library in the code
- **6.** [The Boot Sequence](book/chapters/06-boot.md)
  - The chain
  - What the boot loader gives to the kernel
  - What the kernel does
  - init
  - The initramfs
  - Boot loaders
- **7.** [Boot Loaders Compared](book/chapters/06b-bootloaders.md)
  - Four families
  - The projects
  - License and repository
  - Comparison
- **8.** [MBR, GPT, and UEFI](book/chapters/06c-partitions-uefi.md)
  - The MBR
  - The GPT
  - UEFI
  - U-Boot and UEFI on an Intel board
- **9.** [U-Boot](book/chapters/07-uboot.md)
  - Commands
  - The environment
  - Standard boot
  - Image formats
  - Verified boot
  - Building and porting
- **10.** [The U-Boot Environment, from the Factory to Linux](book/chapters/07b-uboot-env.md)
  - What is stored
  - Where to store it
  - The partitions to create
  - Changing it at the U-Boot prompt
  - Setting it in the factory
  - Access from Linux
  - The projects
  - Security
- **11.** [The Boot Sequences of the Labs](book/chapters/07c-boot-sequences.md)
  - What all kernels do
  - Lab 00: PC, i686
  - Labs 09 and 11: arm64 without a boot loader
  - Lab 10: U-Boot and a signed image
  - Lab 12: network
  - Lab 16: Debian and systemd
  - Lab 18: the complete chain
  - Lab 19: the environment decides
  - Lab 20: four ways to start a PC
  - Finding where it stops
- **12.** [The Linux Kernel: Configure, Build, Install](book/chapters/08-kernel.md)
  - Versions and sources
  - Configuration
  - Building
  - Installing
  - Kernel parameters
- **13.** [The Device Tree](book/chapters/09-device-tree.md)
  - Role and purpose
  - Syntax
  - The property compatible
  - Generating the tree
  - From the boot loader to the driver
  - Overlays
  - Common uses
  - In embedded products
  - Diagnosis
  - Lexicon
  - Bibliography and links

### The Root File System

- **14.** [Contents and Construction of a Root File System](book/chapters/10-rootfs.md)
  - What it must contain
  - Choices to make
  - How to build it
- **15.** [BusyBox and Init](book/chapters/11-busybox.md)
  - One program, many names
  - Configure, build, install
  - BusyBox init
  - Which init?
  - Device nodes and hot plug: mdev
- **16.** [Storage and File Systems](book/chapters/12-storage.md)
  - Two kinds of flash
  - MTD
  - File systems for raw flash
  - Read-only compressed file systems
  - File systems for managed flash and disks
  - File systems in memory
  - Swap and compressed memory
  - A read-only root and a writable layer
  - Choosing
- **17.** [A Catalog of Embedded File Systems](book/chapters/12b-filesystems.md)
  - Overview
  - Read-only file systems
  - Raw flash
  - Block devices
  - In memory and special
  - Microcontrollers
  - Measurements
  - Comparison
- **18.** [Network Boot](book/chapters/13-network-boot.md)
  - The protocols
  - The servers
  - The kernel side

### Build Systems

- **19.** [Buildroot](book/chapters/14-buildroot.md)
  - First system
  - Directories
  - A project outside Buildroot
  - Adding a package
  - Everyday commands
- **20.** [BitBake, OpenEmbedded, and Yocto](book/chapters/15-yocto.md)
  - Concepts
  - A build
  - A recipe
  - Working on a component
  - Buildroot or Yocto?
- **21.** [PTXdist](book/chapters/15b-ptxdist.md)
  - Concepts
  - Everyday use
  - A package
  - Buildroot or PTXdist?
- **22.** [Binary Distributions: Debian, OpenWrt, and Others](book/chapters/16-binary-distributions.md)
  - debootstrap
  - Reducing and securing the result
  - Other systems
- **23.** [Board Support Packages](book/chapters/16b-bsp.md)
  - What a BSP contains
  - Three origins
  - Where to find them
  - Judging a BSP before buying the board
  - Making a BSP: bring-up
  - Organizing the sources
  - Maintaining it for ten years

### Programming the Target

- **24.** [System Calls and Processes](book/chapters/17-processes.md)
  - Kernel mode and user mode
  - Processes
  - Supervising services
- **25.** [Threads](book/chapters/18-threads.md)
  - Creating and joining
  - Data races
  - Mutexes and condition variables
- **26.** [Signals, Pipes, and System V IPC](book/chapters/19-ipc.md)
  - Signals
  - Pipes
  - System V IPC
- **27.** [Hardware from User Space](book/chapters/20-userspace-io.md)
  - First, look for a driver
  - ioctl
  - GPIO
  - I2C
  - SPI
  - When a kernel driver is necessary
- **28.** [Kernel Modules and Drivers](book/chapters/21-drivers.md)
  - The smallest module
  - A character driver
  - A platform driver
  - Debugging a driver

### Making a Product

- **29.** [Real Time](book/chapters/22-realtime.md)
  - Where the delay comes from
  - Preemption models
  - Writing a real-time program
  - Configuring the system
  - Measuring
- **30.** [Graphical Interfaces](book/chapters/23-graphics.md)
  - The layers
  - Choosing a toolkit
  - Practical advice
- **31.** [Debugging and Tracing](book/chapters/24-debugging.md)
  - Start with the simplest
  - Remote debugging with gdb
  - Core dumps
  - The kernel
  - Tracing
  - Watchdog
- **32.** [Size, Boot Time, and Power](book/chapters/25-optimization.md)
  - Size
  - Boot time
  - Power
- **33.** [Security, Secure Boot, and Updates](book/chapters/26-security.md)
  - The basics
  - The chain of trust
  - Updates
  - Vulnerabilities and regulation
- **34.** [Licenses and Compliance](book/chapters/27-licenses.md)
  - The main licenses
  - Frequent questions
  - Doing it in practice

### Real Boards

- **35.** [The Firmware of ARM Boards: Privilege Levels, TF-A, and Boot Chains](book/chapters/27a-boot-chains.md)
  - Privilege levels
  - Why a firmware remains in memory
  - TF-A and its stages
  - Five complete chains
  - Recovering a board that does not start
  - Reading and writing storage from U-Boot
- **36.** [Four Boards, From the SD Card to the Prompt](book/chapters/27b-boards.md)
  - The boards
  - The console
  - Preparing the SD card
  - Where to keep the environment
  - The network
  - The kernel and the root over NFS
  - Fixing the U-Boot environment without U-Boot
- **37.** [Driving the Hardware of a Board](book/chapters/27c-board-hardware.md)
  - Taking an inventory
  - Your own device tree
  - A pin of the connector
  - LEDs
  - A USB device: modules in the kernel
  - An I²C bus: status and pins
  - A driver outside the kernel
  - Leaving the network: the system on the card
- **38.** [Integrating Libraries and Applications](book/chapters/27d-integration.md)
  - Two directories: staging and target
  - The prefix is not the destination
  - The three names of a shared library
  - Autotools
  - CMake
  - Meson
  - pkg-config
  - Everything together
  - Giving the work to Buildroot
  - With systemd
  - Components to reuse
  - Build systems and distributions
- **39.** [Finding the Errors of an Application](book/chapters/27e-app-debugging.md)
  - Which tool for which question
  - First error: strace
  - Second error: ltrace
  - Third error: gdb and the core file
  - The same error seen by valgrind
  - Where does the time go?
  - From an editor
  - What the exercise teaches

### Security in Depth

- **40.** [Threats and Cryptography](book/chapters/27h-crypto.md)
  - What does "secure" mean?
  - Threat modeling
  - Hash functions
  - Symmetric encryption
  - Asymmetric cryptography
  - Certificates and PKI
  - TLS
- **41.** [Hardware Barriers: MMU, TrustZone, and OP-TEE](book/chapters/27i-barriers.md)
  - The memory management unit
  - The devices also access memory
  - TrustZone
  - OP-TEE
  - Looking at the levels
- **42.** [Secure Boot, From the Fuses to the Files](book/chapters/27j-secure-boot.md)
  - What it protects, and what it does not
  - The first link: ROM and fuses
  - The second link: U-Boot and the FIT image
  - The third link: the root file system
  - Encryption
  - Testing the refusals
- **43.** [Keys, Secure Elements, and Measured Boot](book/chapters/27k-keys.md)
  - The life of a key
  - HSM and PKCS#11
  - In the device
  - The keys in the kernel
  - The TPM
  - Measured boot
  - IMA and EVM
- **44.** [Containing a Compromised Service](book/chapters/27l-confinement.md)
  - Discretionary and mandatory control
  - Capabilities
  - Namespaces
  - Control groups
  - seccomp
  - Linux security modules
  - With systemd: everything in one file
- **45.** [Vulnerabilities, Regulation, and Updates in the Field](book/chapters/27m-maintenance.md)
  - The vocabulary
  - The regulation
  - The software bill of materials
  - Choosing versions that can be maintained
  - A/B updates, in detail
  - Before delivery

### The Labs

- **46.** [How to Use the Labs](book/chapters/28-labs.md)
  - The plan
  - Preparation
- **47.** [Labs 01 to 06: Programming](book/chapters/29-labs-programming.md)
  - Lab 01: Processes
  - Lab 02: Threads
  - Lab 03: Signals
  - Lab 04: Pipes
  - Lab 05: System V IPC
  - Lab 06: A Kernel Module
- **48.** [Labs 07 to 09: Toolchain, Kernel, Root File System](book/chapters/30-labs-system.md)
  - Lab 07: Toolchains and C Libraries Compared
  - Lab 08: A Minimal Kernel
  - Lab 09: A BusyBox Root File System
- **49.** [Labs 10 to 12: U-Boot, Buildroot, Network](book/chapters/31-labs-boot.md)
  - Lab 10: U-Boot and Signed Images
  - Lab 11: Buildroot with Your Own Packages
  - Lab 12: Network Boot
- **50.** [Labs 13 to 15: Flash, Device Tree, Buses](book/chapters/32-labs-hardware.md)
  - Lab 13: Raw Flash, UBI, and Overlay
  - Lab 14: The Device Tree
  - Lab 15: GPIO, I2C, and SPI
- **51.** [Labs 00 and 16 to 20: Complete Systems](book/chapters/33-labs-systems.md)
  - Lab 00: The 2010 System with Current Versions
  - Lab 16: A Debian Root File System
  - Lab 17: Latency with PREEMPT_RT
  - Lab 18: The Complete Chain
  - Lab 19: The U-Boot Environment, from the Factory to Linux
  - Lab 20: MBR, GPT, UEFI, and U-Boot on a PC
- **52.** [Labs 21 and 22: Security and Integration](book/chapters/34-labs-security.md)
  - Lab 21: Keys, Signatures, and Confinement
  - Lab 22: Integration and Bug Hunt

### Appendices

- **A.** [Command Cards](book/chapters/90-appendices.md)
- **B.** [Kernel Parameters](book/chapters/90-appendices.md)
- **C.** [From the Original Slides to This Book](book/chapters/90-appendices.md)
- **D.** [The Courses of Bootlin in This Book](book/chapters/90-appendices.md)
- [Glossary](book/chapters/95-glossary.md)
- Bibliography and index (in the PDF)

<!-- toc:end -->

## License

[MIT](LICENSE), with these exceptions:

- the kernel modules of labs 06 and 14 declare the GPL version 2, as the kernel requires;
- `cache/` contains archives of Linux, BusyBox, Buildroot, uClibc-ng and others under their own licenses;
- the chapters of the parts *Real Boards* and *Security in Depth* (`book/chapters/27a-*` to `27m-*`)
  and appendix D are adapted from the courses of Bootlin, © 2004-2026 Bootlin, and keep their license,
  [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/);
- `book/orig/` belongs to the authors of the original documents, which carry no license notice.
