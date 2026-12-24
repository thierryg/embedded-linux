# Real Time {#ch-realtime}

A [real-time]{.idx} system is not a fast system: it is a system whose result is wrong if it comes too late. What counts is the *worst* case, not the average.

- **Soft real time**: a delay degrades the quality. Audio and video players, user interfaces.
- **Hard real time**: a delay is a failure. Motor control, protection, some industrial buses.

## Where the delay comes from {#sec-latency}

![From the event to the reaction](figures/ch22-latency.pdf){#fig-latency width=100%}

The [latency]{.idx} is the sum of these steps. Hardware adds its part: caches, bus contention, frequency changes, exit from a deep sleep state, and on x86 the *system management interrupts*, invisible for the kernel.

## Preemption models {#sec-preemption}

Configuration | Kernel code can be interrupted | For
---|---|---
`CONFIG_PREEMPT_NONE` | Only at chosen points | Servers
`CONFIG_PREEMPT` | Everywhere except in critical sections | General use, desktop
`CONFIG_PREEMPT_LAZY` | Like `PREEMPT`, but ordinary tasks are preempted later | Compromise introduced in 6.13
[`CONFIG_PREEMPT_RT`]{.idx key="PREEMPT\_RT"} | Nearly everywhere | Real time

: Preemption models of the kernel {#tbl-preempt}

PREEMPT_RT transforms most *spinlocks* into mutexes with priority inheritance and executes interrupt handlers in threads, which have a priority like the others. The maximum latency falls; the total throughput decreases a little.

::: history
In 2010, RT-Preempt was a patch to download. It was merged in small steps during twenty years; the option became available in the official kernel with version 6.12 (November 2024). [Xenomai]{.idx} remains an alternative: its version 4 (EVL) adds a second core next to Linux
for the most severe tasks.
:::

Order of magnitude of the worst latency, to be measured on *your* board: some milliseconds or more with a standard kernel under load; below 100 µs with PREEMPT_RT on a well-configured Arm or x86 processor; a microsecond or less on a microcontroller.

## Writing a real-time program {#sec-rt-program}

Policy | Behavior
---|---
`SCHED_OTHER` | Normal, fair sharing
[`SCHED_FIFO`]{.idx key="SCHED\_FIFO"} | Priority 1 to 99; runs until it sleeps or a higher priority arrives
`SCHED_RR` | The same with time slices between equal priorities
`SCHED_DEADLINE` | Declares runtime, deadline, and period; the kernel guarantees the sum

: Scheduling policies {#tbl-sched}

The program of [lab 17](#lab-17) measures the latency and shows the rules:

```{.c include="17-realtime/latency.c"}
```

1. `mlockall()`: a page fault in the loop costs up to milliseconds.
2. A real-time policy, set explicitly with `PTHREAD_EXPLICIT_SCHED`.
3. Memory allocated and touched before the loop.
4. Absolute dates (`TIMER_ABSTIME`): the period does not drift.
5. In the loop: no `malloc()`, no `printf()`, no file access. Give the results to an ordinary thread through a ring buffer.
6. Mutexes shared between priorities use inheritance (`PTHREAD_PRIO_INHERIT`). Otherwise a low-priority thread that holds the lock can be delayed by a medium one, and delay the most important: this is [priority inversion]{.idx}, which made the Mars Pathfinder probe restart in 1997.

::: warning
A `SCHED_FIFO` thread with an infinite loop takes a core for itself. The kernel keeps 5% for the others by default (`/proc/sys/kernel/sched_rt_runtime_us`). Do not remove this protection during development.
:::

## Configuring the system {#sec-rt-system}

- Fix the frequency (`performance` governor) and limit deep sleep states (`/dev/cpu_dma_latency`).
- Reserve a core: `isolcpus=managed_irq,domain,3 nohz_full=3 rcu_nocbs=3`, then `taskset -c 3`.
- Move the interrupts away: `/proc/irq/*/smp_affinity`, `irqaffinity=0-2`.
- Remove the debug options of the kernel (`PROVE_LOCKING`, `KASAN`).

## Measuring {#sec-rt-measure}

[`cyclictest`]{.idx key="cyclictest"}, from the `rt-tests` package, is the reference:

```
# stress-ng --cpu 4 --io 2 --vm 2 --hdd 1 --timeout 24h &
# cyclictest --mlockall --priority=90 --interval=1000 --affinity --histogram=200
```

Measure under load, for hours, with the complete application. If the maximum is too high, the tracer `osnoise`/`timerlat` of the kernel (command `rtla timerlat top`) shows which interrupt or thread caused it.

::: exercises
1. Run lab 17 on a real board or on your PC, with and without PREEMPT_RT. Compare with the emulator.
2. Write a program that shows priority inversion with three threads, then correct it.
:::
