/*
 * shmring.c - case study 05, part 1: System V shared memory and semaphores.
 *
 * Usage: shmring [items]
 *
 * A producer process and a consumer process exchange integers through a ring
 * buffer in shared memory. Three semaphores: a mutex (initial value 1), the
 * number of free slots, and the number of used slots; Dijkstra's P operation is
 * sem_op = -1 and V is sem_op = +1. Everything is removed at the end; objects
 * left by a crash are listed by "ipcs" and removed by "ipcrm".
 */
#define _GNU_SOURCE
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/ipc.h>
#include <sys/sem.h>
#include <sys/shm.h>
#include <sys/wait.h>
#include <unistd.h>

#define SLOTS 16
enum { MUTEX, FREE, USED, NSEMS };

/* Layout of the shared segment. */
struct ring {
	unsigned head, tail;
	int slot[SLOTS];
};

/* Fourth argument of semctl(): the program must define this union itself. */
union semun {
	int val;
	struct semid_ds *buf;
	unsigned short *array;
};

static int semid = -1, shmid = -1;

/* Print the error, remove the IPC objects and exit. */
static void die(const char *what)
{
	perror(what);
	if (shmid >= 0)
		shmctl(shmid, IPC_RMID, NULL);
	if (semid >= 0)
		semctl(semid, 0, IPC_RMID);
	exit(EXIT_FAILURE);
}

/*
 * P (delta -1) or V (delta +1) on one semaphore. SEM_UNDO is requested for the
 * mutex only: the kernel then releases it if its owner dies.
 */
static void sem_change(int sem, int delta)
{
	struct sembuf op = { sem, delta, sem == MUTEX ? SEM_UNDO : 0 };

	while (semop(semid, &op, 1) < 0)
		if (errno != EINTR)
			die("semop");
}

/* Child: put the integers 1 to items in the ring. */
static void produce(struct ring *r, int items)
{
	for (int i = 1; i <= items; i++) {
		sem_change(FREE, -1);
		sem_change(MUTEX, -1);
		r->slot[r->tail++ % SLOTS] = i;
		sem_change(MUTEX, +1);
		sem_change(USED, +1);
	}
}

/* Parent: take the integers and return their sum. */
static long consume(struct ring *r, int items)
{
	long sum = 0;

	for (int i = 0; i < items; i++) {
		sem_change(USED, -1);
		sem_change(MUTEX, -1);
		sum += r->slot[r->head++ % SLOTS];
		sem_change(MUTEX, +1);
		sem_change(FREE, +1);
	}
	return sum;
}

int main(int argc, char *argv[])
{
	int items = argc > 1 ? atoi(argv[1]) : 10000;
	long expected = (long)items * (items + 1) / 2;
	unsigned short initial[NSEMS] = { [MUTEX] = 1, [FREE] = SLOTS, [USED] = 0 };
	union semun arg = { .array = initial };
	struct ring *r;
	long sum;
	pid_t pid;

	/* IPC_PRIVATE: parent and child share the identifiers through fork().
	 * Unrelated programs would agree on a key with ftok(). */
	semid = semget(IPC_PRIVATE, NSEMS, IPC_CREAT | 0600);
	if (semid < 0 || semctl(semid, 0, SETALL, arg) < 0)
		die("semget/semctl");
	shmid = shmget(IPC_PRIVATE, sizeof(*r), IPC_CREAT | 0600); /* zero-filled */
	if (shmid < 0)
		die("shmget");
	r = shmat(shmid, NULL, 0);
	if (r == (void *)-1)
		die("shmat");

	pid = fork();
	if (pid < 0)
		die("fork");
	if (pid == 0) {
		produce(r, items);
		_exit(0);
	}
	sum = consume(r, items);
	waitpid(pid, NULL, 0);

	shmdt(r);
	shmctl(shmid, IPC_RMID, NULL);
	semctl(semid, 0, IPC_RMID);
	printf("%d items, sum %ld, expected %ld\n", items, sum, expected);
	return sum == expected ? 0 : 1;
}
