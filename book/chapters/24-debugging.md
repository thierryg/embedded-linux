# Debugging and Tracing {#ch-debugging}

The target has no screen, little space, and is perhaps on a roof. The tools are cut in two: a small part on the target, and the heavy part, with the symbols and sources, on the host.

For a complete example, in which each tool finds one error of a program, see [chapter 39](#ch-app-debugging).

## Start with the simplest {#sec-debug-simple}

1. **The console**: `dmesg -w`, `loglevel=8`, `earlycon` if nothing appears.
2. **`strace`**: which file is missing, which call fails? This answers half of the questions about a program that "does not start".
3. **`/proc` and `/sys`**: `/proc/PID/{status,maps,fd,stack,wchan}`, `/proc/interrupts`, `/proc/meminfo`.
4. **The logs**: `syslogd -C` of BusyBox keeps a circular buffer in memory, read by `logread`. It does not wear out the flash.

## Remote debugging with gdb {#sec-gdbserver}

```{.seq caption="gdb on the host, gdbserver on the target" #fig-gdbserver}
participants: gdb (host), gdbserver (target), Program
gdb (host) -> gdbserver (target): target remote board:2345
gdbserver (target) -> Program: ptrace(): attach, stop
gdb (host) -> gdbserver (target): breakpoint at 0x4007a0, continue
Program --> gdbserver (target): SIGTRAP
gdbserver (target) --> gdb (host): stopped, registers
gdb (host): finds file and line in its symbols
```

```
# gdbserver :2345 /usr/sbin/labd /etc/labd.conf      # or --attach :2345 PID
$ gdb-multiarch output/build/labd-1.0/labd
(gdb) set sysroot output/staging
(gdb) target remote 192.168.1.101:2345
(gdb) break serve
(gdb) continue
```

The version with symbols stays on the host; the one on the target can be stripped, if both come from the *same* compilation. `set sysroot` gives gdb the libraries of the target instead of those of the PC.

## Core dumps {#sec-core}

A program that crashes at a customer's site can leave a photograph of its memory.

```
# ulimit -c unlimited
# echo '|/usr/sbin/save-core %e %p %t' > /proc/sys/kernel/core_pattern
$ gdb-multiarch -ex 'set sysroot output/staging' -ex 'bt full' program core
```

`save-core` is a script that you write: compress, keep only the last two files, in a partition of limited size.

## The kernel {#sec-debug-kernel}

- An [oops]{.idx key="oops (kernel)"} prints the registers and the call trace. `scripts/decode_stacktrace.sh vmlinux < oops.txt` adds files and lines.
- [pstore]{.idx}/**ramoops** keeps the last messages in a RAM area that survives a warm restart: `/sys/fs/pstore/dmesg-ramoops-0`. It is the only way to know why a remote board restarted. Reserve the area in the device tree.
- With QEMU, `-s -S` waits for gdb before the first instruction: `gdb-multiarch vmlinux -ex 'target remote :1234'`.
- KGDB does the same on a serial port, and JTAG with OpenOCD.

## Tracing {#sec-tracing}

```
# mount -t tracefs tracefs /sys/kernel/tracing; cd /sys/kernel/tracing
# echo function_graph > current_tracer
# echo 'labdev_*' > set_ftrace_filter
# cat trace_pipe
```

Tool | Question answered
---|---
[ftrace]{.idx}, `trace-cmd`, KernelShark | What did the kernel do, in what order?
`perf stat`, `perf record` | Where does the processor spend its time?
eBPF, `bpftrace` | Precise questions; needs more memory and BTF in the kernel
LTTng | Kernel and application traces with very low cost
`valgrind`, `-fsanitize=address` | Memory errors; run the tests on the host or in QEMU, a small target is too slow

: Tracing and measuring tools {#tbl-tracing}

## Watchdog {#sec-watchdog}

A [hardware watchdog]{.idx} is a counter that resets the board when it is not reloaded in time. A program opens `/dev/watchdog` and writes to it regularly.

```{.c}
int fd = open("/dev/watchdog", O_WRONLY);
int timeout = 30;
ioctl(fd, WDIOC_SETTIMEOUT, &timeout);
for (;;) {
	if (application_is_healthy())       /* not only "I am alive" */
		ioctl(fd, WDIOC_KEEPALIVE, 0);
	sleep(10);
}
```

A watchdog fed by a thread that does nothing else only proves that this thread runs. Check the application itself: does it still produce measurements? BusyBox has a `watchdog` applet and systemd has `WatchdogSec=` for services, combined with `RuntimeWatchdogSec=` for the hardware. Start the watchdog in U-Boot, so that the
kernel boot is covered too.

::: exercises
1. Connect gdb to the kernel of lab 08 with `-s -S`, and put a breakpoint in `labdev_write` after loading the module (hint: `lx-symbols`).
2. Trace `labdev` with `function_graph` during `labtest`.
:::
