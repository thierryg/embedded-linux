/*
 * latency.c - measure how late a periodic real-time thread wakes up.
 *
 * Usage: latency [period-us] [loops] [priority]     (default 1000 5000 80)
 *
 * A small cyclictest. It also shows what every real-time program must do:
 * lock its memory, choose SCHED_FIFO, touch the stack in advance, sleep until
 * absolute dates, and allocate and print nothing in the loop.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>

#define BUCKETS 9

/* Parameters and results; the thread writes them, main() reads them after. */
static long period_us = 1000, loops = 5000;
static long min_us = 1L << 30, max_us, sum_us, histogram[BUCKETS];

/* Difference a - b in microseconds. */
static long diff_us(const struct timespec *a, const struct timespec *b)
{
	return (a->tv_sec - b->tv_sec) * 1000000L + (a->tv_nsec - b->tv_nsec) / 1000;
}

/* Use the stack once, so that no page fault happens later in the loop. */
static void prefault_stack(void)
{
	unsigned char dummy[64 * 1024];

	explicit_bzero(dummy, sizeof(dummy));
}

/* The periodic thread. */
static void *periodic(void *arg)
{
	struct timespec next, now;
	long late, limit;
	int b;

	prefault_stack();
	clock_gettime(CLOCK_MONOTONIC, &next);
	for (long i = 0; i < loops; i++) {
		next.tv_nsec += period_us * 1000;
		while (next.tv_nsec >= 1000000000L) {
			next.tv_nsec -= 1000000000L;
			next.tv_sec++;
		}
		clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &next, NULL);
		clock_gettime(CLOCK_MONOTONIC, &now);
		/* a real program would do its work here */
		late = diff_us(&now, &next);
		if (late < min_us)
			min_us = late;
		if (late > max_us)
			max_us = late;
		sum_us += late;
		for (b = 0, limit = 50; b < BUCKETS - 1 && late >= limit; b++)
			limit *= 2;
		histogram[b]++;
	}
	return arg;
}

int main(int argc, char *argv[])
{
	struct sched_param param = { .sched_priority = argc > 3 ? atoi(argv[3]) : 80 };
	pthread_attr_t attr;
	pthread_t thread;
	long limit = 50;
	int err;

	if (argc > 1)
		period_us = atol(argv[1]);
	if (argc > 2)
		loops = atol(argv[2]);
	if (mlockall(MCL_CURRENT | MCL_FUTURE) < 0)
		perror("warning: mlockall");

	pthread_attr_init(&attr);
	pthread_attr_setstacksize(&attr, 256 * 1024);
	pthread_attr_setschedpolicy(&attr, SCHED_FIFO);
	pthread_attr_setschedparam(&attr, &param);
	/* Without this line the policy and the priority are silently ignored. */
	pthread_attr_setinheritsched(&attr, PTHREAD_EXPLICIT_SCHED);
	err = pthread_create(&thread, &attr, periodic, NULL);
	if (err) {
		fprintf(stderr, "SCHED_FIFO thread: %s (root or CAP_SYS_NICE needed)\n", strerror(err));
		return EXIT_FAILURE;
	}
	pthread_join(thread, NULL);

	printf("latency in us: min %ld, average %ld, max %ld (%ld loops of %ld us)\n",
	       min_us, sum_us / loops, max_us, loops, period_us);
	for (int b = 0; b < BUCKETS; b++, limit *= 2)
		printf("  %s %6ld us: %ld\n", b < BUCKETS - 1 ? "< " : ">=",
		       b < BUCKETS - 1 ? limit : limit / 2, histogram[b]);
	return EXIT_SUCCESS;
}
