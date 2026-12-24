/*
 * sensor.c - case study 02, part 2: acquisition thread and processing thread.
 *
 * Usage: sensor [samples]
 *
 * The usual structure of an embedded application: a periodic thread reads a
 * (simulated) sensor every 10 ms and must never wait for the slower thread that
 * processes and prints. Between them, a bounded ring buffer protected by a
 * mutex, with a condition variable to sleep when it is empty. When the buffer is
 * full the oldest sample is dropped and counted: memory use stays constant.
 */
#define _GNU_SOURCE
#include <pthread.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

#define SLOTS 8
#define PERIOD_NS 10000000L /* 10 ms */

/* One measurement. */
struct sample {
	struct timespec when;
	int millidegrees;
};

/* Ring buffer shared by the two threads; everything is protected by lock. */
static struct {
	pthread_mutex_t lock;
	pthread_cond_t not_empty;
	struct sample slot[SLOTS];
	unsigned head, count, dropped;
	bool finished;
} ring = {
	.lock = PTHREAD_MUTEX_INITIALIZER,
	.not_empty = PTHREAD_COND_INITIALIZER,
};

/* Add a sample; never waits for the consumer to free a slot. */
static void ring_put(const struct sample *s)
{
	pthread_mutex_lock(&ring.lock);
	if (ring.count == SLOTS) {
		ring.head = (ring.head + 1) % SLOTS;
		ring.count--;
		ring.dropped++;
	}
	ring.slot[(ring.head + ring.count++) % SLOTS] = *s;
	pthread_cond_signal(&ring.not_empty);
	pthread_mutex_unlock(&ring.lock);
}

/* Take the oldest sample; returns false when the producer has finished. */
static bool ring_get(struct sample *s)
{
	bool ok;

	pthread_mutex_lock(&ring.lock);
	/* A loop, not an if: wake-ups can be spurious. */
	while (!ring.count && !ring.finished)
		pthread_cond_wait(&ring.not_empty, &ring.lock);
	ok = ring.count > 0;
	if (ok) {
		*s = ring.slot[ring.head];
		ring.head = (ring.head + 1) % SLOTS;
		ring.count--;
	}
	pthread_mutex_unlock(&ring.lock);
	return ok;
}

/* Producer: one sample per period, on absolute deadlines so no drift builds up. */
static void *acquire(void *arg)
{
	int samples = *(int *)arg;
	struct timespec next;
	struct sample s;

	pthread_setname_np(pthread_self(), "acquire"); /* visible in top -H */
	clock_gettime(CLOCK_MONOTONIC, &next);
	for (int i = 0; i < samples; i++) {
		next.tv_nsec += PERIOD_NS;
		if (next.tv_nsec >= 1000000000L) {
			next.tv_nsec -= 1000000000L;
			next.tv_sec++;
		}
		clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &next, NULL);
		clock_gettime(CLOCK_MONOTONIC, &s.when);
		s.millidegrees = 21000 + (i % 20) * 50; /* the simulated sensor */
		ring_put(&s);
	}
	pthread_mutex_lock(&ring.lock);
	ring.finished = true;
	pthread_cond_signal(&ring.not_empty);
	pthread_mutex_unlock(&ring.lock);
	return NULL;
}

int main(int argc, char *argv[])
{
	int samples = argc > 1 ? atoi(argv[1]) : 100;
	struct timespec slow = { .tv_nsec = 150000000L };
	unsigned processed = 0;
	pthread_attr_t attr;
	struct sample s;
	pthread_t thread;
	long sum = 0;

	/* With glibc the default is usually 8 MiB of address space per thread. */
	pthread_attr_init(&attr);
	pthread_attr_setstacksize(&attr, 64 * 1024);
	if (pthread_create(&thread, &attr, acquire, &samples)) {
		fprintf(stderr, "cannot create the thread\n");
		return EXIT_FAILURE;
	}
	pthread_attr_destroy(&attr);

	while (ring_get(&s)) {
		sum += s.millidegrees;
		if (++processed % 25 == 0) {
			printf("%ld.%03ld s: average %.3f degrees after %u samples\n",
			       (long)s.when.tv_sec, s.when.tv_nsec / 1000000,
			       sum / 1000.0 / processed, processed);
			nanosleep(&slow, NULL); /* a slow consumer, on purpose */
		}
	}
	pthread_join(thread, NULL);
	printf("produced %d, processed %u, dropped %u\n", samples, processed, ring.dropped);
	return processed + ring.dropped == (unsigned)samples ? 0 : 1;
}
