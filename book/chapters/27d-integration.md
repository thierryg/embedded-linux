# Integrating Libraries and Applications {#ch-integration}

A build system compiles hundreds of projects with one command. The day one of them refuses, you must know what this command does. This chapter integrates several projects by hand, with the three build systems found almost everywhere, then gives them back to Buildroot, and ends with the components and the ready-made systems from which a product is chosen. [Lab 22](#lab-22) does this work for real on a library and two programs.

## Two directories: staging and target {#sec-staging}

A library is installed twice.

- **[staging]{.idx}** contains everything needed to *compile* the next project: headers, `.so` links, `.a` files, `.pc` files, symbols. It is never copied to the board. Buildroot calls it `output/staging`; for a compiler it is a *sysroot*.
- **target** contains what is needed to *execute*: programs, `libfoo.so.2` and the file it points to, data, all stripped.

In lab 22, the library has 71,072 bytes in staging and 67,344 in target; the difference grows quickly with C++ projects, where the symbols can take ten times more space than the code.

![Two destinations for the same project](figures/ch27-staging.pdf){#fig-staging width=95%}

## The prefix is not the destination {#sec-destdir}

The most frequent error when a project is cross-compiled by hand is to confuse two paths:

- the **[prefix]{.idx}** (`--prefix=/usr`) is the place of the files *when they are executed*. It is written in the binaries: directory of configuration, of plugins, of data;
- **[DESTDIR]{.idx}** is a directory added in front, *at the time of the installation only*.

```
$ ./configure --host=arm-linux-gnueabihf --prefix=/usr
$ make
$ make DESTDIR=$STAGING install          # copies to $STAGING/usr/lib…, remembers /usr/lib
```

With `--prefix=$STAGING/usr`, everything compiles, and then the library looks for its configuration in `/home/you/staging/usr/share` on the board. This is what happens with alsa-lib: `Cannot access file …/alsa.conf`.

## The three names of a shared library {#sec-soname}

```
libasound.so            -> libasound.so.2          used by the linker: -lasound; staging only
libasound.so.2          -> libasound.so.2.0.0      SONAME: searched for at execution
libasound.so.2.0.0                                 the file itself
```

The [SONAME]{.idx} is written in the library, and copied into each program linked with it. It changes when the binary interface is broken: a program compiled for `.so.2` cannot take `.so.3` by mistake, and the two can coexist.

```
$ arm-linux-gnueabihf-readelf -d libasound.so.2.0.0 | grep SONAME
$ arm-linux-gnueabihf-readelf -d speaker-test | grep NEEDED
```

`readelf` works on any architecture; `ldd` executes the dynamic loader of the target and does not work on the PC. To follow the dependencies of a complete root file system, a loop on `NEEDED` is sufficient, or `scanelf` (pax-utils), or `patchelf --print-needed`.

Copy with `cp -a`, which keeps the links. A copy that follows them installs the same library three times.

## Autotools {#sec-int-autotools}

[Section](#sec-autotools) presented `configure`. In cross-compilation:

- `--build` is the machine that compiles, `--host` the one that will *execute the program*, `--target` concerns only compilers. The name comes from the time when one compiled compilers;
- `CC=arm-linux-gcc ./configure` without `--host` fails with *cannot run C compiled programs*: configure believes that the compilation is native, and tries to execute a test;
- `CPPFLAGS=-I…` and `LDFLAGS=-L…` indicate a library in staging. With `--with-sysroot` or a toolchain that knows the staging, they are not necessary;
- a test that requires execution can be answered in advance with a cache variable: `ac_cv_func_malloc_0_nonnull=yes`;
- `./configure --help` lists what can be removed: `--disable-topology`, `--disable-alsamixer`, `--disable-nls`, `--without-…`. It is also the best list of dependencies.

A project cloned from git often has no `configure`, only `configure.ac` (formerly `configure.in`): `autoreconf -fi` or its own `autogen.sh` creates it.

## CMake {#sec-int-cmake}

CMake needs a *toolchain file*, once per platform:

```{.cmake include="22-integration/arm64.cmake"}
```

The three `FIND_ROOT_PATH_MODE` lines avoid the classic error: CMake finds the library of the PC in `/usr/lib` and the linking fails with *file in wrong format*.

```
$ cmake -S . -B build -DCMAKE_TOOLCHAIN_FILE=arm64.cmake -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_BUILD_TYPE=Release
$ cmake --build build -j$(nproc)
$ DESTDIR=$STAGING cmake --install build
```

The cache (`CMakeCache.txt`) keeps the first answers: after a change of the toolchain file, delete the directory `build`.

## Meson {#sec-int-meson}

[Meson]{.idx} uses a *cross file*. It distinguishes the tools from the machine:

```{.ini include="22-integration/arm64.ini"}
```

```
$ meson setup build --cross-file arm64.ini --prefix /usr --libdir lib
$ meson compile -C build
$ DESTDIR=$STAGING meson install -C build
```

`cpu_family` and `endian` use a fixed list of names (`arm`, `aarch64`, `riscv64`…). Without `--libdir`, Meson may choose `lib/x86_64-linux-gnu` according to the PC.

## pkg-config {#sec-int-pkgconfig}

A library installs a `.pc` file that says how to use it: `Cflags`, `Libs`, version, dependencies. All build systems use it. In cross-compilation, two variables are necessary, and only two:

```{.sh include="22-integration/build.sh" snippet="pkgconfig"}
```

`PKG_CONFIG_LIBDIR` **replaces** the default directories; `PKG_CONFIG_PATH`, which is seen in many tutorials, only *adds* to them: the libraries of the PC remain visible, and the error appears later. `PKG_CONFIG_SYSROOT_DIR` adds the path of staging in front of `-I` and `-L`:

```
$ pkg-config --cflags --libs track
-I/staging/usr/include -L/staging/usr/lib -ltrack
```

Debian and Buildroot also provide a wrapper per architecture, for example `aarch64-linux-gnu-pkg-config`, which contains these settings.

## Everything together {#sec-int-example}

This is lab 22: a library with Meson, a program with a Makefile, another with CMake.

```{.sh include="22-integration/build.sh" snippet="three"}
```

Then, from staging to target:

```{.sh include="22-integration/build.sh" snippet="target"}
```

If the library is forgotten, the message is the one you will see most often on a board:

```
lister: error while loading shared libraries: libtrack.so.1: cannot open shared object
file: No such file or directory
```

The same words *No such file or directory* when the **program** itself exists means something else: its dynamic loader is missing (`readelf -l program | grep interpreter`): another C library, or another ABI.

## Giving the work to Buildroot {#sec-int-buildroot}

Once the project is understood, a package is a few lines ([section](#sec-br-package)). The infrastructure already knows the cross file, the staging, and the installation:

```makefile
# package/lister/lister.mk
LISTER_VERSION = 1.0
LISTER_SITE = $(call github,example,lister,v$(LISTER_VERSION))
LISTER_LICENSE = MIT
LISTER_LICENSE_FILES = LICENSE
LISTER_DEPENDENCIES = host-pkgconf track

$(eval $(cmake-package))
```

Infrastructure | Project
---|---
`autotools-package` | `./configure`; `_CONF_OPTS`, `_AUTORECONF = YES` if necessary
`cmake-package`, `meson-package` | Idem, with `_CONF_OPTS`
`generic-package` | Makefile: you write `_BUILD_CMDS` and `_INSTALL_TARGET_CMDS`
`kernel-module` | Module outside the kernel; called **before** `generic-package`
`python-package`, `golang-package`, `cargo-package` | Languages with their own tools

: Infrastructures of Buildroot {#tbl-int-br}

A library also needs `_INSTALL_STAGING = YES`, otherwise the next package does not find its headers. A kernel module is described in five lines:

```makefile
NUNCHUK_DRIVER_VERSION = 1.0
NUNCHUK_DRIVER_SITE = $(BR2_EXTERNAL_MYPRODUCT_PATH)/src/nunchuk
NUNCHUK_DRIVER_SITE_METHOD = local
NUNCHUK_DRIVER_LICENSE = GPL-2.0

$(eval $(kernel-module))
$(eval $(generic-package))
```

Its `Config.in` contains `depends on BR2_LINUX_KERNEL`. The laboratory guides put these files in Buildroot itself; the external directory (`BR2_EXTERNAL`, [section](#sec-br-external)) is preferable, because the version of Buildroot can then change without a merge.

Useful after the first complete build: `make graph-depends` and `make graph-size` (they need *graphviz* and *matplotlib*), `make <package>-rebuild`, `make <package>-show-info`, `make legal-info`, `make pkg-stats`. Files of the configuration, such as `/etc/init.d/S03modprobe` or `mpd.conf`, belong to an *overlay* ([section](#sec-br-external)), never to `output/target`, which is erased.

### An example: a music player {#sec-int-mpd}

The Bootlin labs build a complete small product in this way: MPD (*Music Player Daemon*) plays the files on the USB audio card, `mpc` or a program controls it through the network or a local socket, and the nunchuk serves as a remote control. The choice of a daemon with a protocol, instead of a library in the application, is characteristic of a good Linux product: each part is tested alone, with a command.

```
# speaker-test -t sine -c 2 -l 1             # the sound card
# mpc update && mpc add / && mpc play        # the daemon
# evtest                                     # the remote control
```

## With systemd {#sec-int-systemd}

Two things change if systemd replaces the init scripts: a C library with all the functions is needed (glibc in practice; support for musl is experimental since systemd 259, with several components missing), and `udev` replaces `mdev`, so that the loop on the MODALIAS files disappears. In Buildroot: *System configuration → Init system → systemd*. The device tree of the kernel stays the same, but the options of the kernel do not: `CONFIG_CGROUPS`, `CONFIG_TMPFS_XATTR`, `CONFIG_AUTOFS_FS`, `CONFIG_FHANDLE`…: the file `README` of systemd has the list.

A service becomes a unit file. The dependencies replace the numbers `S03`, `S95`:

```ini
[Unit]
Description=Remote control of the player
Requires=mpd.service
After=mpd.service

[Service]
ExecStart=/usr/bin/remote
Restart=on-failure
RestartSec=2

[Install]
WantedBy=multi-user.target
```

```
# systemctl --failed
# journalctl -u remote -b
# systemd-analyze critical-chain
```

[Section](#sec-systemd-hardening) shows how to restrict it.

## Components to reuse {#sec-int-components}

Before writing, look for what exists. The slides present a large panorama; these are the projects that a product meets most often.

Need | Components
---|---
Files and small tools | BusyBox, Toybox; `util-linux`, `coreutils` for complete versions
Web interface | lighttpd, nginx, uhttpd, BusyBox httpd
Remote access | Dropbear, OpenSSH
Network | iproute2, systemd-networkd, NetworkManager, ConnMan; `nftables`
Wi-Fi, Bluetooth, modem | `wpa_supplicant` or iwd, `hostapd`; BlueZ; ModemManager, ofono
Messages between processes | D-Bus; MQTT with Mosquitto towards the outside
Time | chrony, systemd-timesyncd, linuxptp
Audio | ALSA library; PipeWire for several programs
Video, camera | GStreamer, FFmpeg, libcamera
Display | DRM and libdrm, Mesa, Wayland with Weston or cage
Interface | Qt, GTK, LVGL, Slint; a browser in kiosk mode (WPE WebKit)
Data | SQLite; `cJSON`, `libyaml`, `protobuf-c`
Cryptography | OpenSSL 3, Mbed TLS, wolfSSL
Update | RAUC, SWUpdate, Mender, OSTree ([chapter 45](#ch-maintenance))

: Free components for a product {#tbl-int-components}

### Multimedia {#sec-int-media}

The kernel supplies three interfaces: ALSA for sound, V4L2 for cameras and for the hardware codecs, DRM for the display. Above, [GStreamer]{.idx} connects elements in a *pipeline*, and automatically chooses the hardware decoder if its plugin has a sufficient rank:

```
$ gst-launch-1.0 videotestsrc ! videoconvert ! autovideosink
$ gst-launch-1.0 filesrc location=film.mp4 ! decodebin3 ! kmssink
$ gst-inspect-1.0 | grep v4l2                     # are the hardware codecs seen?
```

The performance depends on one thing: images must pass from one element to the next *without copy* (dma-buf). A copy of 1080p images at 60 Hz costs 180 MB/s even in NV12, more than many small processors can support.

### A web interface or a local one {#sec-int-ui}

For an interface *by the network*, a small HTTP server and a program that answers (CGI, FastCGI, WebSocket) are sufficient; all the display is done by the browser of the user. For a *local* screen, a browser engine (WPE WebKit, Chromium) wants at least 512 MB of memory and a GPU; compare with Qt, Slint, or LVGL in [chapter 30](#ch-graphics).

### Languages {#sec-int-languages}

C remains the common base. **Rust** prevents most memory errors, and Buildroot and Yocto know how to cross-compile it. **Go** gives a static binary of several megabytes, without dependencies. **Python** is comfortable for tools and prototypes: 20 to 40 MB, a slow start, and modules in C to cross-compile. **Lua** occupies 300 KB and is good for scripts inside an application. The question to ask is not the speed, but the update: each language brings its own packages, therefore its own inventory of vulnerabilities ([chapter 45](#ch-maintenance)).

Four questions before adopting one: is it still maintained, and by how many people? What license, and is it compatible with the product ([chapter 34](#ch-licenses))? What does it drag with it (`graph-depends`)? How are its vulnerabilities announced?

## Build systems and distributions {#sec-int-distributions}

Family | Projects | Choice
---|---|---
Compile everything, one image | Buildroot, PTXdist | One product, one team, reproducible image
Compile everything, packages and layers | Yocto/OpenEmbedded | A range of products, several teams
Compile everything, network devices | OpenWrt | Routers; packages, web interface
Assemble packages of a distribution | `debos`, `mmdebstrap`, ELBE, Isar, `mkosi` | Nothing or little to modify in the packages
Ready-made system | Raspberry Pi OS, Armbian, Ubuntu Core | Prototype, small series
Specialized | Automotive Grade Linux, webOS OSE, postmarketOS, Android (AOSP) | Their domain only

: Where a system can come from {#tbl-int-distros}

Debian assembles quickly, and its security team follows the packages, but the image is large, has many services, and what you install is what the mirror contains on that day: use `snapshot.debian.org` for a reproducible image. Which architectures are official changes: Debian 13 supports arm64, armhf and riscv64, and has dropped mipsel; armel is in its last version.

The support time of the build system is that of your product: Yocto publishes a version supported for four years every two years (6.0 *wrynose* until April 2030, 5.0 *scarthgap* until April 2028), Buildroot an annual LTS version since 2025.02, now supported for three years.

::: exercises
1. In `build.sh`, replace `PKG_CONFIG_LIBDIR` with `PKG_CONFIG_PATH`, and ask for a library that exists only on the PC. What is the error, and at which stage?
2. Integrate `libgpiod` by hand (autotools; `--enable-tools`), with the same script. Which files go into target?
3. Break the interface of `libtrack` (add a parameter to `track_name()`), change nothing else, and run the old `player`. What should have been changed in `meson.build`?
4. Write the external Buildroot directory for the three projects of the lab.
:::
