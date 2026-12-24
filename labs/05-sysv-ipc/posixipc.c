/*
 * posixipc.c - case study 05, part 3: the same ring with the POSIX interfaces.
 *
 * Usage: posixipc [items]
 *
 * shm_open() + mmap() replace shmget()/shmat(), and process-shared sem_t objects
 * inside the segment replace semget()/semop(). Operations without contention do
 * not enter the kernel, and the names live in /dev/shm.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <semaphore.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <unistd.h>

#define SLOTS 16

/* Layout of the shared segment, semaphores included. */
struct ring {
	sem_t free, used;
	unsigned head, tail; /* one producer, one consumer: no mutex needed */
	int slot[SLOTS];
};

/* sem_wait() that survives a signal. */
static void take(sem_t *s)
{
	while (sem_wait(s) < 0 && errno == EINTR)
		;
}

int main(int argc, char *argv[])
{
	int items = argc > 1 ? atoi(argv[1]) : 10000;
	long sum = 0, expected = (long)items * (items + 1) / 2;
	struct ring *r;
	char name[64];
	int fd;

	snprintf(name, sizeof(name), "/lab05-%d", getpid());
	fd = shm_open(name, O_RDWR | O_CREAT | O_EXCL, 0600);
	if (fd < 0 || ftruncate(fd, sizeof(*r)) < 0) {
		perror("shm_open/ftruncate");
		return EXIT_FAILURE;
	}
	r = mmap(NULL, sizeof(*r), PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
	shm_unlink(name); /* the name is not needed any more: nothing can leak */
	close(fd);
	if (r == MAP_FAILED) {
		perror("mmap");
		return EXIT_FAILURE;
	}
	sem_init(&r->free, 1, SLOTS); /* 1: shared between processes */
	sem_init(&r->used, 1, 0);

	switch (fork()) {
	case -1:
		perror("fork");
		return EXIT_FAILURE;
	case 0:
		for (int i = 1; i <= items; i++) {
			take(&r->free);
			r->slot[r->tail++ % SLOTS] = i;
			sem_post(&r->used);
		}
		_exit(0);
	}
	for (int i = 0; i < items; i++) {
		take(&r->used);
		sum += r->slot[r->head++ % SLOTS];
		sem_post(&r->free);
	}
	wait(NULL);
	printf("%d items, sum %ld, expected %ld\n", items, sum, expected);
	return sum == expected ? 0 : 1;
}
