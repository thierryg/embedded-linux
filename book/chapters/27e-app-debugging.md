# Finding the Errors of an Application {#ch-app-debugging}

[Chapter 31](#ch-debugging) presented the tools of debugging, above all for the kernel and the system. This chapter shows the *method* for an application, on a program that compiles without any warning and does not work. It is inspired by an exercise of Bootlin: a remote control for a music player, with errors that each tool reveals in turn. The program and all the outputs below come from [lab 22](#lab-22).

## Which tool for which question {#sec-which-tool}

Question | Tool | Needs
---|---|---
Which files, sockets, errors of the system? | [strace]{.idx} | Nothing: any binary
Which library calls, with which arguments? | [ltrace]{.idx} | A dynamic binary
Where does it stop, with which values? | `gdb`, `gdbserver` | Symbols on the PC only
Where did it stop yesterday, at the customer's? | *core* file | `ulimit -c`, `core_pattern`
Who writes outside its memory, who does not free? | AddressSanitizer, valgrind | Recompilation; or much time and memory
Where does the time go? | `perf` | Symbols, frame pointers
What does the kernel do meanwhile? | ftrace, `perf trace`, bpftrace | Options of the kernel

: A question for each tool {#tbl-app-tools}

Compile with `-g -O2`, install the stripped version on the board, and **keep the version with symbols**, with the same build identifier. Without it, the core files of customers are worthless. Buildroot keeps it in `output/staging` and `output/build`; `file` displays the `BuildID` of the two versions, which must be equal.

## First error: strace {#sec-hunt-strace}

```
$ ./remote class
no remote control found. Is the driver loaded?
```

The message accuses the driver. `strace` shows what the program really did, without its sources:

```
$ strace -e trace=openat ./remote class
openat(AT_FDCWD, "input0/name", O_RDONLY) = -1 ENOENT (No such file or directory)
openat(AT_FDCWD, "input1/name", O_RDONLY) = -1 ENOENT (No such file or directory)
```

The path is relative: the name returned by `scandir()` does not contain the directory. The driver was innocent. The error in the program is not only this path, it is also the `if (!f) continue;` without a message: an ignored error always returns in the form of a false explanation.

Useful options:

```
$ strace -f -o trace.txt -tt -T ./program       # children, date, duration of each call
$ strace -p $(pidof mpd) -e trace=network       # a program already running
$ strace -y -e trace=file ./program             # names of the descriptors
$ strace -c ./program                           # table: number and time per call
$ strace -e inject=openat:error=ENOSPC:when=3 ./program      # simulates a full disk
```

The last one deserves to be known: it tests the error paths that nobody tests. `strace` slows a program down a great deal (each call stops it twice): do not conclude anything about performance from it.

## Second error: ltrace {#sec-hunt-ltrace}

The path is corrected, the files open, and the message is the same. No system call is wrong any more: the error is inside the program. `ltrace` displays the calls to libraries:

```
$ ltrace -e strcmp ./remote class
libc.so.6->strcmp("input0", "input1")            = -1
remote->strcmp("Power Button", "Lab remote")     = 4
remote->strcmp("Lab Remote", "Lab remote")       = -32
```

`Lab Remote`, `Lab remote`: a capital letter. (The first line is the sort made by `alphasort`, inside the C library.) The same type of error exists in the original exercise, where the driver says *Wii Nunchuk* and the program *Wii Nunchuck*.

`ltrace` does not support all architectures and all binaries well: a program linked with `-Wl,-z,now` and compiled without a PLT shows nothing. `gdb` always works:

```
$ gdb -batch -ex 'break strcmp' -ex run -ex up -ex 'print name' --args ./remote class
```

## Third error: gdb and the core file {#sec-hunt-gdb}

The program works, reads its keys, and stops when it is asked to quit:

```
$ ./remote class < keys
track 1
track 2
track 1
free(): double free detected in tcache 2
Aborted (core dumped)
```

On the board, only the small `gdbserver` is needed; the debugger, the symbols, and the sources stay on the PC:

```
# gdbserver :2345 ./remote class                      on the board
$ aarch64-linux-gnu-gdb staging/usr/bin/remote        on the PC
(gdb) set sysroot /path/to/staging
(gdb) target remote 192.168.0.100:2345
(gdb) continue
Program received signal SIGABRT, Aborted.
(gdb) backtrace
```

The interesting lines are those of our program, under ten functions of the C library:

```
#10 0x0000644707438286 in player_close (p=0x64473bf5a480) at remote.c:34
#11 0x00006447074385a4 in main (argc=2, argv=0x7ffd44a191d8) at remote.c:92
```

`set sysroot` is necessary so that the debugger reads the libraries of the board and not those of the PC; without it, the call stack is false or absent. `gdbserver :2345` listens on all interfaces and gives full control of the process to whoever connects: only on a development network.

### After the fact: the core file {#sec-hunt-core}

```
# ulimit -c unlimited
# echo '/data/cores/%e.%p.%t' > /proc/sys/kernel/core_pattern
$ aarch64-linux-gnu-gdb staging/usr/bin/remote core.remote.412
(gdb) set sysroot /path/to/staging
(gdb) backtrace full
(gdb) thread apply all backtrace
```

If `core_pattern` begins with `|`, the kernel sends the file to a program: `systemd-coredump` (`coredumpctl debug remote`), or, in a product, your own script that keeps the last three compressed. A core file contains the memory of the process, thus perhaps passwords and personal data: protect it, and do not send it anywhere without thinking of that.

`kill -ABRT <pid>` produces a core file from a program that is blocked, not stopped: often the only means of understanding a deadlock at a customer's.

## The same error seen by valgrind {#sec-hunt-valgrind}

gdb shows where the program *stops*, which is not always where the error is. [valgrind]{.idx} executes the program in a simulated processor and follows each byte:

```
$ valgrind -q ./remote class < keys
Invalid read of size 1
   by 0x109275: player_close (remote.c:33)
   by 0x1095A3: main (remote.c:92)
 Address 0x4a61710 is 0 bytes inside a block of size 8 free'd
   at 0x484787F: free (vg_replace_malloc.c:989)
   by 0x109583: main (remote.c:88)
```

Everything is there: who reads (line 33), who had already freed (line 88). The error exists *before* the double `free`: the text was displayed from freed memory, and this display could be correct for years. One owner per object is the rule: `player_close()` frees, nobody else does.

The program runs 20 to 50 times slower, and valgrind has to support the instructions of the processor. On a small board, compile rather with `-fsanitize=address,undefined`, which costs a factor of 2 or 3, or test the logic of the application on the PC: an application whose hardware access is separated can be tested there completely.

## Where does the time go? {#sec-hunt-perf}

```
# perf stat ./program                     # instructions, cycles, cache misses, context switches
# perf top                                # the whole system, live
# perf record -g -p $(pidof mpd) -- sleep 10
# perf report --stdio | head -40
```

`perf` is built from the sources of the kernel (`tools/perf`; `BR2_PACKAGE_LINUX_TOOLS_PERF` in Buildroot) and needs `CONFIG_PERF_EVENTS`. Without symbols, it displays addresses; without `-fno-omit-frame-pointer` (or `--call-graph dwarf`, voluminous), the callers are false. To read the results on the PC: `perf report --symfs /path/to/staging`. A *flame graph* presents the same data in a readable form.

A program that uses 5% of the processor but responds slowly is waiting: `perf` does not see it. Return to `strace -T`, `perf sched`, or `perf trace`.

### Other observers {#sec-hunt-others}

Tool | What it gives
---|---
`valgrind --tool=callgrind`, `kcachegrind` | Exact number of instructions per function and per caller, without statistics, 50 times slower
`valgrind --tool=massif`, `ms_print` | Curve of the memory used, and by whom
`valgrind --tool=helgrind` | Data races; ThreadSanitizer is faster
`gprof` | Old: requires `-pg`, does not see libraries or threads well; prefer `perf`
`trace-cmd record -e sched`, `kernelshark` | Drawing of who was running on which core
`hotspot` | Graphical reading of `perf.data`
`minicoredumper` | Reduced core files: stacks and chosen variables only

: Other profilers and tracers {#tbl-other-tools}

## From an editor {#sec-hunt-ide}

VS Code or any editor that speaks to gdb does the same. `launch.json`, with the C/C++ extension:

```json
{
  "version": "0.2.0",
  "configurations": [{
    "name": "remote on the board",
    "type": "cppdbg",
    "request": "launch",
    "program": "${workspaceFolder}/remote",
    "cwd": "${workspaceFolder}",
    "MIMode": "gdb",
    "miDebuggerPath": "/path/to/host/bin/aarch64-linux-gdb",
    "miDebuggerServerAddress": "192.168.0.100:2345",
    "setupCommands": [{ "text": "set sysroot /path/to/staging" }],
    "preLaunchTask": "deploy"
  }]
}
```

The task `deploy` (in `tasks.json`) compiles, copies with `scp`, and starts `gdbserver --once` by `ssh`. With `compile_commands.json` (Meson creates it, CMake with `-DCMAKE_EXPORT_COMPILE_COMMANDS=ON`), the editor knows the headers of the *target*, and stops underlining correct code.

## What the exercise teaches {#sec-hunt-lessons}

1. Read the message, then **check** it: the first one lied.
2. Observe from the outside (`strace`, `ltrace`) before you modify the program: a few seconds, without compilation.
3. Correct one error at a time, and test again: here each error hid the next.
4. The compiler saw nothing with `-Wall -Wextra`. Add `-fanalyzer`, the sanitizers, and a test of the *end* of the program.

::: exercises
1. Run `remote/hunt.sh`, then find the three errors with only AddressSanitizer and `gdb`. Which one can no memory tool find?
2. Cross-compile `remote` and debug it in `qemu-aarch64 -g 2345`: this option replaces `gdbserver`.
3. Use `strace -e inject=…` to make `openat` fail with `EMFILE`. What should the program say?
4. Write a handler of `core_pattern` which keeps three compressed files at most and never fills the partition.
:::
