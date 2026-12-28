# Preface {- #preface}

```{=latex}
\markboth{Preface}{Preface}
```

This book explains how to put Linux in a product: how to choose the hardware, build a toolchain, start the board,
configure a kernel, assemble a root file system, automate all of it, write the software that drives the hardware, and
ship something that can be updated and maintained. It is written for developers who know C and the Linux command
line, and who have never built a system from source, or who have done it without knowing why each step is needed.

## Where it comes from {-}

Training documents, most of them in French, are translated, merged, corrected, and expanded here:

- the course *Formation Linux Embarqué*, in its two versions of May 2010 (108 slides) [@leclerc2010] and October 2010
  (116 slides) [@course2010oct], about toolchains, file systems, network
  boot, the kernel, BusyBox, Buildroot, and BitBake;
- a workshop for beginners (2013, 68 slides) [@workshop2013], about the hardware, the boot process, root file
  systems, processes, threads, signals, pipes, System V IPC, and kernel modules. It announced six case studies,
  whose text was not in the slides: labs 01 to 06 are complete versions of them.

- two courses by Bootlin, *Embedded Linux system development* (552 slides, and laboratory guides for four boards) and
  *Embedded Linux security* (317 slides, and a laboratory guide), in their editions of December 2026
  [@bootlin-embedded; @bootlin-security]: the parts [Real Boards](#ch-boot-chains) and [Security in Depth](#ch-crypto) come from them.
  Unlike the others, they are in English and recent: here the work consisted in explaining, checking, and completing.

Bullet points became explanations. Everything was compared with the current state of the projects: fifteen years
changed almost every version, removed some tools, and turned several recommendations around.

::: history
Boxes in this color tell what the original slides said, and why it was wrong or is no longer true.
:::

## Versions {-}

The labs use the releases that were current in December 2026: **Linux 7.3.11**, **uClibc-ng 1.0.60**, **BusyBox
1.38.0**, **Buildroot 2026.11**, **U-Boot 2026.10**, and the cross compiler of Debian 13 (gcc 14.2, glibc 2.41).
They are defined in one file, `labs/env.sh`. For a product, prefer a kernel branch with long-term support
([section on versions](#sec-kernel-versions)); the labs work the same way.

## The labs {-}

[Part IX](#ch-labs) contains twenty-three labs. None needs a board: they run in QEMU, on a virtual machine with a 64-bit
Arm processor, or directly on the PC. The part [Real Boards](#ch-boot-chains) gives the commands for four real boards. Everything they use can be installed on Debian, Ubuntu, Linux Mint, Fedora, Red Hat Enterprise Linux,
or Gentoo with `make deps`, or used from the container described by `labs/Dockerfile`. The outputs printed in this book
were produced by the labs; numbers such as times, addresses, and process identifiers will differ on your machine.

Listings with a title such as *labs/01-processes/spawn.c* are read from the files when the book is built: the code
printed is the code that is compiled and tested.

## Conventions {-}

- `$` starts a command typed on the development machine, the *host*; `#` a command typed as root, usually on the
  board, the *target*; `=>` a command typed at the U-Boot prompt.
- `$LAB_WORK` is the directory where the labs build (`~/embedded-lab` by default).
- A number in brackets refers to the bibliography on page \pageref{bibliography-page}.

## License {-}

The text and the programs are distributed under the MIT license, except the kernel modules, which declare the GPL
version 2 as the kernel requires, and the parts *Real Boards* and *Security in Depth* with appendix D, which are
adapted from the courses of Bootlin and keep their license, [Creative Commons Attribution-ShareAlike 3.0](https://creativecommons.org/licenses/by-sa/3.0/):
you may share and adapt them if you name the authors (Bootlin, then this book), indicate the changes, and keep this license. The original documents belong to their authors.
