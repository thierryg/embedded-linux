# Graphical Interfaces {#ch-graphics}

Many devices have a screen. The complete stack of a desktop, with a window manager and an environment, is rarely suitable: it is heavy, and the product shows one application.

## The layers {#sec-graphics-stack}

![Graphics stack of an embedded system](figures/ch23-stack.pdf){#fig-graphics width=90%}

**[DRM/KMS]{.idx}** is the interface of the kernel: *KMS* (kernel mode setting) sets the resolution and shows a buffer without tearing; *DRM* gives access to the GPU. `libdrm`, `modetest`, and `/dev/dri/card0` belong to it.

**[Framebuffer]{.idx}** (`/dev/fb0`) is the old interface: a memory area that represents the screen. Any program can `mmap()` it and write pixels. DRM drivers can emulate it. No new driver is accepted for it.

**Mesa** implements OpenGL ES and Vulkan with free drivers for many GPUs: Mali (Panfrost, Lima), Adreno (Freedreno), VideoCore, Vivante (Etnaviv).

**[Wayland]{.idx}** connects several applications to one compositor. *Weston* is the reference; `cage` shows a single application (kiosk). It has replaced the X Window System on embedded devices.

## Choosing a toolkit {#sec-toolkits}

Toolkit | Language | License | Needs | For
---|---|---|---|---
[LVGL]{.idx} | C | MIT | Less than 1 MB; framebuffer or DRM; no GPU | Small screens, also microcontrollers
[Qt]{.idx} (Widgets, Quick) | C++, QML | LGPL 3 / GPL 3 / commercial | Tens of MB; GPU advised for Quick | Rich interfaces
GTK 4 | C, bindings | LGPL 2.1+ | Wayland or X11, GPU advised | GNOME-style applications
SDL | C | zlib | Small | Games, direct drawing
Slint | Rust, C++ | GPL / royalty-free / commercial | Small; GPU optional | A lighter alternative to Qt
Web (WPE WebKit, Chromium) | HTML | LGPL, BSD | Hundreds of MB of RAM | Teams of web developers
Flutter | Dart | BSD | GPU | Interfaces shared with telephones

: Toolkits for embedded interfaces {#tbl-toolkits}

### Orders of magnitude {#sec-gui-sizes}

The slides gave these values, which remain instructive for the *old* solutions still found in the field:

Solution of 2010 | License | ROM
---|---|---
Nano-X | MPL or GPL | Less than 100 KB (50 to 250 KB of RAM)
DirectFB | LGPL | 1 to 1.5 MB
wxEmbedded | LGPL | 1 to 2.5 MB
MiniGUI | GPL or commercial | 1 to 3 MB (up to 8 MB of RAM)
GTK on DirectFB | LGPL | 4.5 MB
KDrive (Tiny-X) | X11 | 5.4 MB
Qt | LGPL or commercial | 16 MB
Complete X11 server | X11 | 16 MB (5 MB of RAM)
KDE; GNOME | GPL, LGPL | 26 MB; 96 MB (11 and 14 MB of RAM)

: Sizes announced by the course in 2010 {#tbl-gui-2010}

The current versions are much larger. Measure yours with `make graph-size` in Buildroot.

::: history
The course compared the solutions of 2010. Here is what became of them.

- **DirectFB**: no longer developed; replaced by DRM/KMS with Wayland.
- **Nano-X (Microwindows)**: maintained by a few people, for very small systems.
- **KDrive (Tiny-X)**: merged in the X.Org server; hardly used.
- **Qt for Embedded Linux, Qtopia/Qt Extended**: the windowing system of Qt 4 was replaced by the *platform plugins* of Qt 5 and 6: `eglfs`, `linuxfb`, `wayland`. Qtopia is abandoned.
- **GTK/DirectFB**: removed from GTK.
- **MiniGUI**: still developed, mostly used in Asia; also runs on real-time systems, with threads, processes, or a single task.
- **FLTK**: still exists, small and in C++, with its interface designer FLUID. **FLNX** (FLTK on Nano-X) and **wxEmbedded** (wxWidgets without another toolkit) are abandoned.
- Without a window manager, DirectFB and GTK showed only *one* application: SaWMan or Matchbox added the management of windows. The Wayland compositor has this role today.
:::

## Practical advice {#sec-gui-advice}

- **License of Qt**: under the LGPL version 3, the user must be able to replace the Qt library on the device. If the product refuses modified software (secure boot), consult a lawyer or buy the commercial license.
- **First image**: show a logo from U-Boot, then keep the screen on until the application (*seamless boot*), rather than a black screen for ten seconds.
- **Memory**: a buffer of 1920 × 1080 in 32 bits is 8 MB; three are usually necessary. At 60 frames per second, the display alone reads 500 MB/s: on a small SoC this slows down the processor.
- **Touch**: the kernel delivers events in `/dev/input/event*`; `libinput` interprets them. Test with `evtest`.
- **Tests without a board**: LVGL and Qt run on the PC; QEMU offers a display with `-device virtio-gpu-pci`.

::: exercises
1. Write a program that fills `/dev/dri/card0` with one color using *dumb buffers* (`DRM_IOCTL_MODE_CREATE_DUMB`), without a library except libdrm.
2. For a screen of 800 × 480 in 16 bits, calculate the memory and the bandwidth.
:::
