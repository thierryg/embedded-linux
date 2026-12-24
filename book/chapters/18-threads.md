# Threads {#ch-threads}

[Threads]{.idx key="thread"} are several flows of execution in one process. They share the memory, the open files, and the identity; each has its stack, its registers, its signal mask, and its `errno`.

Aspect | Processes | Threads
---|---|---
Memory | Separate; share explicitly | Common: every global variable is shared
Creation | Slower | Faster
Communication | Pipes, sockets, shared memory | Variables, with a lock
A crash | One process | All the threads
Typical use | Separate services, different privileges | Acquisition + processing in one application

: Processes and threads {#tbl-proc-threads}

::: history
The workshop said that threads avoid the "context switch". They do not: changing threads is a context switch too, only cheaper because the address space, and therefore the translation cache, stays the same.
:::

## Creating and joining {#sec-pthread-create}

```{.c}
int pthread_create(pthread_t *thread, const pthread_attr_t *attr,
                   void *(*start_routine)(void *), void *arg);
int pthread_join(pthread_t thread, void **retval);
```

These functions *return* the error number; they do not change `errno`. Compile with `-pthread`.

Do not pass the address of a loop variable as `arg`: it will have changed when the thread reads it. Either join each thread or detach it; otherwise its stack is never freed.

The stack of a thread is reserved at its creation, 8 MB of address space with glibc by default. Only the pages used take memory, but with `mlockall()`, as real-time programs do, *everything* is allocated. Set the size:

```{.c}
pthread_attr_init(&attr);
pthread_attr_setstacksize(&attr, 64 * 1024);
```

## Data races {#sec-races}

`counter = counter + 1` is three operations: read, add, write. Two threads can read the same value; one of the increments is lost. The result is unpredictable, often right on the PC of the developer and wrong in the product.

```{.c include="02-threads/race.c"}
```

On the host, four threads making 200,000 increments each gave:

```
expected    800000
unprotected 628942 (6.1 ms)
mutex       800000 (41.7 ms)
atomic      800000 (15.4 ms)
```

One run in five was lost without a word. In the emulated Arm run that followed, the unprotected version printed 800000: **a correct result does not prove that the program is correct**. Use the tool made for this: compile with `-fsanitize=thread`, and the program reports each race, with both stacks.

`volatile` is not a protection: it prevents the compiler from removing an access, but neither makes it atomic nor orders it for the other cores. This matters even more on Arm, whose memory model reorders more than that of x86.

## Mutexes and condition variables {#sec-mutex}

- A [mutex]{.idx} (`pthread_mutex_lock()`, `pthread_mutex_unlock()`) gives exclusive access to data. Write in a comment *which* data it protects.
- A [condition variable]{.idx} (`pthread_cond_wait()`, `pthread_cond_signal()`) lets a thread sleep until a state is reached. It is always used with a mutex and **in a loop** which tests the state.

Rules that avoid deadlocks: always take several mutexes in the same order; hold them for a short time; never call an unknown function or wait for a device while holding one.

### The usual structure: producer and consumer {#sec-producer}

```{.seq caption="An acquisition thread that never waits" #fig-ring}
participants: acquire thread, ring buffer, main thread
main thread -> ring buffer: ring_get(): empty, sleep
acquire thread -> ring buffer: ring_put(sample 1)
ring buffer --> main thread: signal: wake up
main thread: processing (slow)
acquire thread -> ring buffer: ring_put(2 … 9)
acquire thread -> ring buffer: ring_put(10): full, drop the oldest
main thread -> ring buffer: ring_get(): sample 3
```

```{.c include="02-threads/sensor.c"}
```

Three decisions deserve a discussion in any real project: the size of the buffer; what to do when it is full (drop the oldest, drop the newest, or block); and how it is reported. Here the loss is counted and printed: `produced 100, processed 83, dropped 17`.

::: exercises
1. Do [lab 02](#lab-02). Compile `race.c` with `-fsanitize=thread`.
2. Replace the condition variable of `sensor.c` with an `eventfd()` and `poll()`. When is this preferable?
3. Which buffer size avoids any loss in this program? Calculate, then test.
:::
