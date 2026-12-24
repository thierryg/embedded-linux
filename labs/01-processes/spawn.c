/*
 * spawn.c - case study 01, part 1: create a process, run a program, get its
 * result.
 *
 * Usage: spawn program [argument...]
 *
 * Shows fork(), execvp(), wait4() and the decoding of the wait status, plus the
 * CPU time and the peak memory of the child: on a small board these two numbers
 * matter as much as the exit status.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>

int main(int argc, char *argv[])
{
	struct rusage ru;
	int status;
	pid_t pid;

	if (argc < 2) {
		fprintf(stderr, "usage: %s program [argument...]\n", argv[0]);
		return 2;
	}
	printf("parent: PID %d, parent PID %d\n", getpid(), getppid());
	fflush(stdout); /* otherwise the child would print the buffer again */

	pid = fork();
	if (pid < 0) {
		perror("fork");
		return EXIT_FAILURE;
	}
	if (pid == 0) {
		printf("child:  PID %d, parent PID %d\n", getpid(), getppid());
		fflush(stdout); /* execvp() would discard the buffer */
		execvp(argv[1], argv + 1);
		/* execvp() returns only on error. */
		fprintf(stderr, "%s: %s\n", argv[1], strerror(errno));
		_exit(errno == ENOENT ? 127 : 126);
	}

	while (wait4(pid, &status, 0, &ru) < 0) {
		if (errno != EINTR) {
			perror("wait4");
			return EXIT_FAILURE;
		}
	}
	if (WIFEXITED(status))
		printf("child %d: exit status %d\n", pid, WEXITSTATUS(status));
	else if (WIFSIGNALED(status))
		printf("child %d: killed by signal %d (%s)%s\n", pid,
		       WTERMSIG(status), strsignal(WTERMSIG(status)),
		       WCOREDUMP(status) ? ", core dumped" : "");
	printf("child %d: user %ld ms, system %ld ms, peak memory %ld KiB\n", pid,
	       ru.ru_utime.tv_sec * 1000L + ru.ru_utime.tv_usec / 1000L,
	       ru.ru_stime.tv_sec * 1000L + ru.ru_stime.tv_usec / 1000L,
	       ru.ru_maxrss);
	return WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
}
