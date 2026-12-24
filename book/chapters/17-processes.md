# System Calls and Processes {#ch-processes}

This part presents the programming interfaces used by nearly every embedded application. They are the same as on a PC; what changes is the attention given to memory, to restarts, and to errors that nobody will see on a screen.

## Kernel mode and user mode {#sec-modes}

The processor has at least two levels of privilege.

Aspect | [Kernel mode]{.idx} | [User mode]{.idx}
---|---|---
Who | The kernel and its modules | All programs, even those of root
Hardware | Direct access | None: must ask the kernel
Memory | All of it | Its own address space
An error | Can stop or corrupt the whole system | Stops one process

: Kernel mode and user mode {#tbl-modes}

::: history
The workshop wrote that a crash in kernel mode "can make the hardware unusable". It is possible, by writing wrong values in the registers of a power supply or in the flash that contains the boot loader, but exceptional. The usual result is a frozen
system that restarts normally, and corrupted files.
:::

A program asks for a service with a [system call]{.idx}: a special instruction (`svc` on Arm, `syscall` on x86) changes the mode and jumps to a single entry point of the kernel, which checks every argument.

```{.seq caption="A read(), from the program to the driver" #fig-syscall}
participants: Program, C library, Kernel, Driver
Program -> C library: read(fd, buf, 100)
C library -> Kernel: svc #0 (number 63 on arm64)
Kernel: checks fd, the address, the rights
Kernel -> Driver: labdev_read()
Driver --> Kernel: 5 bytes, or -EAGAIN
Kernel --> C library: result in a register
C library --> Program: 5, or -1 and errno
```

The C library hides this in ordinary functions. On error they return -1 and set `errno`; `strace program` prints each call with its result, and is the best diagnostic tool for an unknown program.

Group | Calls
---|---
Files | `open()`, `close()`, `read()`, `write()`, `lseek()`, `ioctl()`, `mmap()`, `access()`, `chmod()`, `chown()`, `chdir()`
Processes | `fork()`, `execve()`, `exit()`, `wait4()`, `getpid()`, `getppid()`, `getuid()`, `getgid()`
Signals | `kill()`, `sigaction()`, `sigprocmask()`
Special | `chroot()`, `mount()`, `reboot()`, `inotify_init1()`, `inotify_add_watch()`

: Some system calls {#tbl-syscalls}

::: tip
`access()` checks the permission at one moment; it can change before the `open()` that follows. Open the file directly and handle the error.
:::

## Processes {#sec-processes}

A [process]{.idx} is a program in execution: an address space, open files, an identity, and at least one thread. Each has a number, the PID, and a parent, the PPID. The first, PID 1, is init; the kernel starts it.

Memory area | Content
---|---
Text | Instructions; shared between the processes that run the same program, read-only
Data, BSS | Global and static variables, initialized or zero
Heap | `malloc()`
Mappings | Shared libraries, `mmap()`
Stack | Local variables, return addresses

: Memory of a process {#tbl-memory}

`/proc/PID/maps` and `/proc/PID/smaps_rollup` show them on the target. The line `Pss` (proportional set size) of the second is the honest measure of memory: shared pages are divided between their users.

### fork, exec, wait {#sec-fork}

```{.seq caption="Creating a process and collecting its status" #fig-fork}
participants: Parent, Kernel, Child
Parent -> Kernel: fork()
Kernel -> Child: created: same memory (copy on write)
Kernel --> Parent: PID of the child
Child -> Kernel: execve("/usr/sbin/labd")
Kernel: new program, same PID, same open files
Parent -> Kernel: waitpid()
Child -> Kernel: exit(3)
Kernel --> Parent: status: exited, 3
```

`fork()` duplicates the process: it returns twice, the PID of the child in the parent and 0 in the child. The memory is copied only when one of them writes (*copy on write*). `execve()` replaces the program and keeps the PID. Three rules avoid most errors:

- **Collect the children.** Until its parent reads the status, a dead process stays as a [zombie]{.idx}. A program that runs for years and forgets this fills the process table.
- **Decode the status** with `WIFEXITED()`, `WIFSIGNALED()`…; the integer is not the exit code.
- **Do not give your files to the child**: open with `O_CLOEXEC`.

The first program of lab 01 shows them:

```{.c include="01-processes/spawn.c"}
```

::: portability
`fork()` needs an MMU. On a processor without one, use `posix_spawn()` or `vfork()` followed immediately by `execve()`. `posix_spawn()` is also a good choice for a very large process.
:::

## Supervising services {#sec-supervision}

An embedded system has no operator. If a service dies, something must notice and restart it: init (`respawn`), systemd (`Restart=on-failure`), or a program of yours. The second program of the lab is a small supervisor that shows the necessary elements:

- it waits for `SIGCHLD` synchronously, without a handler;
- it calls `waitpid()` in a loop, because several deaths can produce a single signal;
- it limits the rate of restarts;
- it is a *subreaper*: orphans come to it as they come to PID 1;
- it stops its services politely, then by force.

```{.c include="01-processes/supervisor.c"}
```

Above the supervisor, a hardware [watchdog]{.idx} restarts the board if everything is frozen: see [section](#sec-watchdog).

::: exercises
1. Do [lab 01](#lab-01). Supervise a service that ignores `SIGTERM` (`trap '' TERM` in a shell script). What happens when the supervisor stops?
2. Run the supervisor under `strace -f`. How many system calls does it make per second at rest? Can it be zero?
:::
