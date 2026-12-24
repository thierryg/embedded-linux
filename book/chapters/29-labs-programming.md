# Labs 01 to 06: Programming {#ch-labs-programming}

Labs 01 to 05 have the same commands: `make` for the PC, `make check` to test, `make check-arm` to compile for arm64 and test in QEMU user mode.

## Lab 01: Processes {#lab-01}

**Goal.** Create a process, execute a program, interpret its end; then write a small supervisor.

**Files.** `labs/01-processes/`: `spawn.c`, `supervisor.c`, `test.sh`. The listings are in [chapter 24](#sec-fork).

### Part 1: spawn

1. Write a program that prints its PID and PPID, then calls `fork()`. In the child, execute the command given as argument with `execvp()`.
2. In the parent, wait for the child and print whether it exited or was killed.
3. Return the same status as a shell: the exit code, or 128 + the number of the signal.
4. Replace `waitpid()` with `wait4()` and print the CPU time and the peak memory.

```
$ ./build/native/spawn sh -c 'exit 3'
parent: PID 7, parent PID 1
child:  PID 8, parent PID 7
child 8: exit status 3
child 8: user 0 ms, system 1 ms, peak memory 1664 KiB
$ ./build/native/spawn sh -c 'kill -SEGV $$'
…
child 10: killed by signal 11 (Segmentation fault), core dumped
```

### Part 2: supervisor

1. Start each command given as argument; keep its PID.
2. When a command ends, start it again after one second.
3. On `SIGTERM`, stop all commands, wait at most three seconds, then use `SIGKILL`.
4. Adopt orphans with `prctl(PR_SET_CHILD_SUBREAPER)`.

```
$ ./build/native/supervisor 'sleep 1000' 'exit 1'
supervisor: started "sleep 1000" (PID 13, start 1)
supervisor: started "exit 1" (PID 15, start 1)
supervisor: "exit 1" ended (status 1)
supervisor: started "exit 1" (PID 16, start 2)
```

**Questions.**

1. Remove `fflush(stdout)` before `fork()` and send the output to a file. Why is a line printed twice?
2. Why does the child call `_exit()` and not `exit()`?
3. Why does the supervisor unblock the signals before `execl()`?

**Answers.** (1) The buffer of `stdout` is copied with the memory, then written by each process. (2) `exit()` would write the inherited buffers again and execute the functions registered by the parent. (3) The mask of blocked signals survives `execve()`: the service would never receive `SIGTERM`.

## Lab 02: Threads {#lab-02}

**Goal.** See a data race, correct it in two ways, then build the producer/consumer structure of a data logger.

**Files.** `labs/02-threads/`: `race.c`, `sensor.c`. Listings in [chapter 25](#sec-races).

1. Four threads increment a global variable 200,000 times. Run it ten times. Is the total always the same?
2. Protect it with a mutex, then with `atomic_fetch_add_explicit()`. Measure the time of each version.
3. Write a thread that produces a sample every 10 ms on *absolute* dates, and a ring buffer of 8 places.
4. The main thread reads the samples and stops for 150 ms every 25 samples. Choose what to do when the buffer is full, and count the losses.

```
$ ./build/native/sensor
157410.793 s: average 21.400 degrees after 25 samples
157411.113 s: average 21.460 degrees after 50 samples
157411.433 s: average 21.453 degrees after 75 samples
produced 100, processed 83, dropped 17
```

**Questions.** (1) Why is `pthread_cond_wait()` in a `while` and not an `if`? (2) What is wrong with `nanosleep(10 ms)` in a periodic loop? (3) Which buffer size avoids the losses?

**Answers.** (1) A wake-up can be spurious, or another consumer may already have taken the sample. (2) The duration of the work is added to each period: the drift accumulates. (3) During 150 ms, 15 samples arrive: at least 15 or 16 places are needed, more with a margin.

## Lab 03: Signals {#lab-03}

**Goal.** Catch, ignore, and block signals; then write a daemon without handlers.

**Files.** `labs/03-signals/`: `sigdemo.c`, `reload.c`. Listings in [chapter 26](#sec-signals).

1. Install a handler for `SIGUSR1` with `SA_SIGINFO`, and show which process sent the signal, but *not* from the handler.
2. Ignore `SIGUSR2`. Block `SIGTERM` during a simulated critical section and show with `sigpending()` that it is waiting.
3. Write a program with `signalfd()`, `timerfd_create()`, and `poll()`, which reads a period from a file, reads it again on `SIGHUP`, and refuses invalid values **by keeping the old one**.

```
$ ./build/native/sigdemo & sleep 0.3; kill -USR1 $!; sleep 1; kill -TERM $!
PID 20
SIGUSR1 received 1 time(s), last from PID 1
SIGTERM is pending; it waits for the end of the section
clean stop after SIGTERM
```

**Questions.** (1) Send `SIGUSR1` ten times very quickly. Is the counter 10? (2) What happens if you forget `sigprocmask()` before `signalfd()`?

**Answers.** (1) Often not: ordinary signals do not accumulate. Use real-time signals (`SIGRTMIN`) and `sigqueue()` if each one counts. (2) The default action is executed: `SIGHUP` terminates the program.

## Lab 04: Pipes {#lab-04}

**Goal.** Build what the shell does for `a | b`, then a logger that receives lines from any program.

**Files.** `labs/04-pipes/`: `pipeline.c`, `fifolog.c`. Listings in [chapter 26](#sec-pipes).

1. Create a pipe, two children, and connect them with `dup2()`.
2. Remove one `close()` in the parent and observe that the reader never ends. Put it back.
3. Test with `yes` and `head -n 2`. How does `yes` stop?
4. Write a logger that reads a FIFO, adds the time to each line, and limits the size of its file by renaming it.

```
$ ./build/native/pipeline 'yes' 'head -n 2'
y
y
statuses: 141 0
$ ./build/native/fifolog /tmp/lab.fifo /tmp/lab.log 1000 &
$ echo "door open" > /tmp/lab.fifo
$ cat /tmp/lab.log
```

141 = 128 + 13: `yes` was killed by `SIGPIPE`.

**Questions.** (1) Why does the logger open the FIFO in read *and* write mode? (2) Two programs write lines of 5,000 bytes at the same time. What can happen? (3) What becomes of a client that writes when the logger is absent?

**Answers.** (1) It is its own writer, so it never sees the end of the file. (2) Above `PIPE_BUF` (4,096 bytes) the writes can be mixed. (3) `open()` in write mode waits; with `O_NONBLOCK` it fails with `ENXIO`.

## Lab 05: System V IPC {#lab-05}

**Goal.** Exchange data by shared memory protected by semaphores; order messages by priority; compare with POSIX.

**Files.** `labs/05-sysv-ipc/`: `shmring.c`, `msgq.c`, `posixipc.c`. Listings in [chapter 26](#sec-sysv).

1. Create a set of three semaphores (mutex, free places, used places) and a segment containing a ring of 16 integers.
2. A child produces the integers from 1 to *n*, the parent adds them. The sum must be *n*(*n*+1)/2.
3. Swap the P operations on `FREE` and `MUTEX`. Explain the deadlock.
4. Write the message queue example so that an alarm passes before the measurements.
5. Write the ring again with `shm_open()`, `mmap()`, and `sem_t`.

```
$ time ./build/native/shmring 200000
200000 items, sum 20000100000, expected 20000100000
real    0m1.123s
$ time ./build/native/posixipc 200000
200000 items, sum 20000100000, expected 20000100000
real    0m0.226s
```

The POSIX version is five times faster here: most of its operations do not enter the kernel, and with one producer and one consumer the mutex is not needed, because each changes only its own index.

**Question.** Kill `shmring` with `SIGKILL` and execute `ipcs`. What remains, and how do you remove it?

**Answer.** The semaphores and the segment remain until `ipcrm` or a restart. The POSIX program removed the name at once with `shm_unlink()`; its memory disappears with the last process.

## Lab 06: A Kernel Module {#lab-06}

**Goal.** Compile a module for the kernel of the board, write a complete character driver, and test it from user space.

**You need** labs 08 and 09. **Files.** `labs/06-kernel-module/`: `hello.c`, `labdev.c`, `labdev.h`, `labtest.c`. Listings in [chapter 28](#ch-drivers).

1. Write `hello.c` with two parameters. Refuse an invalid parameter in the initialization function.
2. Register a `miscdevice`. Implement `write()` and `read()` on a buffer of 4 KB, first without sleeping.
3. Add the wait queues: a reader sleeps until there is data. Support `O_NONBLOCK`.
4. Add `poll()`, two `ioctl()` requests, and a sysfs attribute.
5. Write the test program *before* you think that the driver is finished.

```
$ make check
[    3.397684] hello: hello, board
[    3.397781] hello: hello, board
[    3.419880] hello: goodbye, board
crw-rw----    1 root     root       10, 257 Jan  1 00:00 /dev/labdev
ok  : open /dev/labdev
…
ok  : blocking read is woken up
ok  : it slept until the write
lab 06: OK
LABTEST PASS
```

**Questions.** (1) What does `rmmod labdev` answer while a program has the device open? (2) Why `mutex_lock_interruptible()`? (3) What happens if `copy_to_user()` is replaced with `memcpy()`?

**Answers.** (1) `Resource temporarily unavailable`: `.owner = THIS_MODULE` counts the users. (2) So that Ctrl+C works while waiting. (3) It may seem to work, but a bad pointer from a program stops the kernel task, or lets a program write in kernel memory: it is a security hole. On processors with protection of user memory (PAN on arm64, SMAP on x86) the access fails at once.
