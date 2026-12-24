# Signals, Pipes, and System V IPC {#ch-ipc}

Processes are isolated. The kernel offers several means of communication, from the simplest to the fastest.

Mechanism | Carries | Between | Remarks
---|---|---|---
Signal | A number | Processes of the same user | Asynchronous; for events, not for data
Pipe | Bytes, one direction | Relatives | The `|` of the shell
Named pipe (FIFO) | Bytes, one direction | Any | A name in the file system
Unix socket | Bytes or messages, both directions, descriptors | Any | The best general choice; can identify the client
Message queue | Messages with priority | Any | System V or POSIX
Shared memory | Everything | Any | The fastest; needs synchronization
Semaphore | A counter | Any | Synchronization only
D-Bus | Calls and events | Any | Standard on systems with systemd; a daemon

: Communication between processes {#tbl-ipc}

## Signals {#sec-signals}

A [signal]{.idx} interrupts a process to announce an event: Ctrl+C (`SIGINT`), a request to stop (`SIGTERM`), an invalid memory access (`SIGSEGV`), the end of a child (`SIGCHLD`). `kill -l` lists them.

Signal | Number (arm64, x86) | Default action | Meaning
---|---:|---|---
`SIGHUP` | 1 | Terminate | Terminal closed; for a daemon: reload the configuration
`SIGINT` | 2 | Terminate | Ctrl+C
`SIGQUIT` | 3 | Core dump | Ctrl+\\
`SIGABRT` | 6 | Core dump | `abort()`, failed `assert()`
`SIGKILL` | 9 | Terminate | Cannot be caught
`SIGUSR1`, `SIGUSR2` | 10, 12 | Terminate | Free for the application
`SIGSEGV` | 11 | Core dump | Invalid memory access
`SIGPIPE` | 13 | Terminate | Write to a pipe without reader
`SIGALRM` | 14 | Terminate | `alarm()`
`SIGTERM` | 15 | Terminate | Polite request to stop
`SIGCHLD` | 17 | Ignore | A child has ended
`SIGSTOP`, `SIGCONT` | 19, 18 | Stop, continue | `SIGSTOP` cannot be caught

: Common signals {#tbl-signals}

A process can leave the default action, **ignore** the signal, **catch** it with a handler, or **block** it: the signal then stays pending until it is unblocked. Ordinary signals do not accumulate: two pending `SIGUSR1` are delivered once.

### sigaction, not signal {#sec-sigaction}

::: history
The workshop explained that `signal()` has two defects: it does not block other signals during the handler and resets the action to its default. The second depends on the system: glibc under Linux keeps the handler, and System V reset it. Precisely because its
behavior varies, use `sigaction()`.
:::

```{.c include="03-signals/sigdemo.c"}
```

A handler can run between any two instructions, for example in the middle of `malloc()`. It may only call [async-signal-safe]{.idx} functions, listed in `man 7 signal-safety`: neither `printf()` nor `malloc()` is one. The good method: set a flag of type `volatile sig_atomic_t`, and do
the work in the main loop.

An interrupted system call returns `EINTR`, unless the flag `SA_RESTART` asks to restart it. This is useful both ways: without the flag, `SIGTERM` wakes up a program that waits in `read()`.

### Signals in an event loop {#sec-signalfd}

`signalfd()` is a cleaner solution: signals are blocked, and read from a file descriptor. All the events of the program, timers, sockets, and signals, then arrive in one `poll()`:

```{.c include="03-signals/reload.c"}
```

## Pipes {#sec-pipes}

```{.c}
int pipe(int pipefd[2]);        /* pipefd[0]: read end; pipefd[1]: write end */
```

- `read()` waits if the pipe is empty, and returns 0 (end of file) when **all** the write ends are closed.
- `write()` waits if it is full (64 KB by default). If there is no reader left, the process receives `SIGPIPE`; if the signal is ignored, the error is `EPIPE`.
- Writes of at most `PIPE_BUF` bytes (4,096) are atomic: messages from several writers are not mixed.

The most common error is a write end left open, often in the parent: the reader never sees the end.

```{.c include="04-pipes/pipeline.c"}
```

A [named pipe]{.idx} (*FIFO*), created by `mkfifo()`, connects processes that are not related. `open()` waits for the other side. A server that opens it in read-only mode receives an end of file each time the last client leaves; opening it for reading *and writing*
avoids this. `unlink()` removes the name.

```{.c include="04-pipes/fifolog.c"}
```

## System V IPC {#sec-sysv}

These three mechanisms date from the 1980s. They are still found in industrial applications. Their objects are not files: they have a numeric key (`ftok()` or `IPC_PRIVATE`), and **survive the processes**. `ipcs` lists them and `ipcrm` removes them. The kernel needs `CONFIG_SYSVIPC`.

### Semaphores {#sec-semaphores}

A [semaphore]{.idx}, invented by Edsger Dijkstra in the 1960s, is a counter with two operations: **P** waits until the counter is positive and decrements it; **V** increments it and wakes up a waiter. Initialized to 1, it protects a resource; initialized to *n*, it counts *n* free places.

```{.c}
int semget(key_t key, int nsems, int semflg);
int semctl(int semid, int semnum, int cmd, ...);
int semop(int semid, struct sembuf *sops, size_t nsops);
```

System V semaphores come in sets. The creation and the initialization are two separate steps: another process can see the semaphore before it has its value. The flag `SEM_UNDO` makes the kernel cancel the operations of a process that dies. Use it for a lock,
not for a counter of free places.

### Shared memory {#sec-shm}

`shmget()` creates a segment, `shmat()` attaches it to the address space, `shmdt()` detaches it, and `shmctl(IPC_RMID)` removes it after the last detachment. The two processes can have it at **different addresses**: never store pointers in it.

```{.c include="05-sysv-ipc/shmring.c"}
```

### Message queues {#sec-msgq}

`msgsnd()` adds a message with a positive type; `msgrcv()` takes the first of the queue (type 0), the first of a given type (positive), or the one with the lowest type up to a limit (negative). In the lab, the alarm sent last is received first:

```
4 messages waiting
type 1: door open
type 2: temperature 21.5
type 2: temperature 21.7
type 3: end
```

### The POSIX versions {#sec-posix-ipc}

For new code, prefer the POSIX interfaces, whose objects are file descriptors with names:

System V | POSIX
---|---
`semget()`, `semop()` | `sem_open()` or `sem_init(…, 1, n)`, `sem_wait()`, `sem_post()`
`shmget()`, `shmat()` | `shm_open()`, `ftruncate()`, `mmap()`
`msgget()`, `msgsnd()`, `msgrcv()` | `mq_open()`, `mq_send()`, `mq_receive()`

: System V and POSIX IPC {#tbl-sysv-posix}

```{.c include="05-sysv-ipc/posixipc.c"}
```

::: exercises
1. Do labs [03](#lab-03), [04](#lab-04), and [05](#lab-05).
2. Kill `shmring` with `SIGKILL` during its work. What does `ipcs` show? What about `posixipc`?
3. Replace the FIFO of `fifolog` with a Unix datagram socket. What do you gain?
:::
