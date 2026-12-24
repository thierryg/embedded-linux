# BusyBox and Init {#ch-busybox}

[BusyBox]{.idx} is one executable that contains more than 300 commands: shell, `ls`, `mount`, `ip`, `vi`, a DHCP client and server, a small HTTP server, init. It is distributed under
the GPL version 2.

## One program, many names {#sec-busybox-links}

Each command is a link to the same file. BusyBox looks at the name with which it was called (`argv[0]`) and executes the corresponding *applet*:

```
$ ls -l bin sbin | grep busybox
-rwxr-xr-x 1 … busybox
lrwxrwxrwx 1 … cat -> busybox
lrwxrwxrwx 1 … init -> ../bin/busybox
$ busybox sha256sum file          # also works without a link
```

The size comes from sharing: argument parsing, output, and error messages exist once. The static version of the lab, with all default applets and glibc, is 2.1 MB; a dynamic version with
uClibc-ng and a reduced selection is about 500 KB.

The options are fewer than those of the GNU tools. A script written on a PC with bash arrays or `sed` extensions may fail: test the scripts with `busybox sh`.

## Configure, build, install {#sec-busybox-build}

The method is that of the kernel, with the same tool:

```
$ make defconfig                # most features; good start
$ make menuconfig               # or allnoconfig, then add
$ make CROSS_COMPILE=aarch64-linux-gnu- -j8
$ make CONFIG_PREFIX=/path/to/rootfs install
```

The fragment of the lab changes two options:

```{.sh include="09-busybox-rootfs/busybox.config"}
```

::: portability
BusyBox labels each release *stable* or *unstable*. 1.38.0 (May 2026) is announced as unstable, like the first release of each series, and is nevertheless the version that Buildroot ships. The labs found one defect
in it: `ubiattach` documents the option `-O` but rejects it, because the option was added to the wrong command in `miscutils/ubi_tools.c`. Test what you use.
:::

## BusyBox init {#sec-busybox-init}

`/sbin/init` reads `/etc/inittab`. Each line has four fields separated by colons:

```
terminal:ignored:action:command
```

The first is a terminal in `/dev` (empty: the console), the second exists for compatibility and is ignored: BusyBox has no [runlevel]{.idx}s.

Action | When | Restarted?
---|---|---
`sysinit` | First; init waits for the end | No
`wait` | After `sysinit`; init waits | No
`once` | After `wait`; without waiting | No
`respawn` | After `once` | Yes, each time it ends
`askfirst` | Like `respawn`, but waits for Enter | Yes
`ctrlaltdel` | Ctrl+Alt+Del | –
`shutdown` | Before halt, reboot, poweroff | –
`restart` | On `SIGQUIT`: init executes this command in its place | –

: Actions of BusyBox init {#tbl-inittab}

```{.sh include="09-busybox-rootfs/skeleton/etc/inittab"}
```

```{.sh include="09-busybox-rootfs/skeleton/etc/init.d/rcS"}
```

A service with `respawn` must stay in the foreground. If it becomes a daemon by itself, its first process ends immediately, and init starts another copy every second.

::: history
The slide with the format of `inittab` listed two different fields with the name *action*; the last one is the *command*. The example of `rcS` remounted the root in read-write mode,
which needs `/proc` first with some versions of `mount`, and configured the network with `ifconfig`; use `ip`. The option `getty 115200 ttyS0` remains right: it asks for a login on the serial port.
:::

## Which init? {#sec-init-choice}

BusyBox init | System V style scripts | [systemd]{.idx}
---|---|---
One table and one script | `/etc/init.d/S??name start` in order | Units, dependencies, parallel start
A few KB | A few KB more | Several MB, with its libraries; needs glibc or a recent musl version
No supervision except `respawn` | None by default | Restart policy, watchdog, resource limits, sandboxing
Any C library | Any C library | Needs options of the kernel: control groups, `fhandle`…

: Init systems compared {#tbl-init-compared}

Buildroot uses the first two together: `inittab` starts `/etc/init.d/rcS`, which executes the scripts `S01…` to `S99…` in alphabetical order with the argument `start`, and
`rcK` executes them in reverse with `stop`. A script for the daemon of [lab 11](#lab-11):

```{.sh include="11-buildroot/external/package/labd/S80labd"}
```

The same service for systemd, which adds isolation in two lines:

```{.ini include="11-buildroot/external/package/labd/labd.service"}
```

::: tip
Choose systemd when there are many services with dependencies, or when its functions (watchdog, sandbox, journal, network) replace code you would have to write. Choose BusyBox init when you
can list the processes of the product on one page.
:::

## Device nodes and hot plug: mdev {#sec-mdev}

`mdev -s` examines `/sys` at boot and sets the permissions according to `/etc/mdev.conf`. For devices that arrive later, the kernel can execute a program for each event (`/proc/sys/kernel/hotplug`, an
old mechanism that must be enabled with `CONFIG_UEVENT_HELPER`), or `mdev -d` runs as a daemon and receives the events on a netlink socket: this is the current method.

```
# /etc/mdev.conf: regular expression, owner:group, mode, action
ttyS[0-9]*      root:dialout 660
sd[a-z][0-9]    root:disk    660 */etc/automount.sh
$MODALIAS=.*    root:root    660 @modprobe "$MODALIAS"
```

The last line loads the driver of each device that appears.

::: exercises
1. In lab 09, add an HTTP server that restarts by itself. Kill it and observe.
2. Write the `S80` script of your application, then its systemd unit. How does each react if the program stops after one second, every time?
3. Configure BusyBox for a rescue system: shell, network, `tftp`, `flashcp`. How small can it be?
:::
