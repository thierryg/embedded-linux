/*
 * race.c - case study 02, part 1: why shared data needs protection.
 *
 * Usage: race [increments-per-thread]
 *
 * Four threads increment the same counter, first without any protection, then
 * with a mutex, then with an atomic operation. The first total is usually wrong
 * as soon as two threads really run at the same time; the program also prints
 * the cost of each solution.
 */
#define _GNU_SOURCE
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define THREADS 4

static long increments = 1000000;
static volatile long plain; /* volatile: keep every access; NOT a protection */
static long locked;
static atomic_long atomic;
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;

/* Read, add, write back: three steps that another thread can interleave. */
static void *unprotected(void *arg)
{
	for (long i = 0; i < increments; i++)
		plain = plain + 1;
	return arg;
}

/* One thread at a time between lock and unlock. */
static void *with_mutex(void *arg)
{
	for (long i = 0; i < increments; i++) {
		pthread_mutex_lock(&lock);
		locked++;
		pthread_mutex_unlock(&lock);
	}
	return arg;
}

/* One indivisible read-modify-write operation. */
static void *with_atomic(void *arg)
{
	for (long i = 0; i < increments; i++)
		atomic_fetch_add_explicit(&atomic, 1, memory_order_relaxed);
	return arg;
}

/* Run a function in THREADS threads and return the elapsed time in ms. */
static double run(void *(*function)(void *))
{
	struct timespec a, b;
	pthread_t t[THREADS];
	int i, err;

	clock_gettime(CLOCK_MONOTONIC, &a);
	for (i = 0; i < THREADS; i++) {
		/* pthread functions return the error; they do not set errno. */
		err = pthread_create(&t[i], NULL, function, NULL);
		if (err) {
			fprintf(stderr, "pthread_create: %s\n", strerror(err));
			exit(EXIT_FAILURE);
		}
	}
	for (i = 0; i < THREADS; i++)
		pthread_join(t[i], NULL);
	clock_gettime(CLOCK_MONOTONIC, &b);
	return (b.tv_sec - a.tv_sec) * 1e3 + (b.tv_nsec - a.tv_nsec) / 1e6;
}

int main(int argc, char *argv[])
{
	double ms;

	if (argc > 1)
		increments = atol(argv[1]);
	printf("expected    %ld\n", THREADS * increments);
	ms = run(unprotected);
	printf("unprotected %ld (%.1f ms)\n", plain, ms);
	ms = run(with_mutex);
	printf("mutex       %ld (%.1f ms)\n", locked, ms);
	ms = run(with_atomic);
	printf("atomic      %ld (%.1f ms)\n", atomic_load(&atomic), ms);
	return locked == THREADS * increments && atomic_load(&atomic) == locked ? 0 : 1;
}
