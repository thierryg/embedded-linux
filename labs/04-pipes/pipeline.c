/*
 * pipeline.c - case study 04, part 1: build "producer | consumer" by hand.
 *
 * Usage: pipeline "command 1" "command 2"
 *
 * What a shell does for a pipe: one pipe(), two fork(), dup2() to connect the
 * standard streams, and above all close() of every end that is not used. If the
 * parent kept the write end open, the consumer would never see end-of-file.
 */
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <unistd.h>

/* Start a command with "from" connected to its descriptor "to". */
static pid_t start(const char *command, int from, int to)
{
	pid_t pid = fork();

	if (pid < 0) {
		perror("fork");
		exit(EXIT_FAILURE);
	}
	if (pid == 0) {
		/* The copy made by dup2() stays open in the new program; the
		 * originals, opened with O_CLOEXEC, disappear at exec. */
		if (dup2(from, to) < 0)
			_exit(126);
		execl("/bin/sh", "sh", "-c", command, (char *)NULL);
		_exit(127);
	}
	return pid;
}

/* Turn a wait status into the number that a shell would report. */
static int shell_status(int status)
{
	return WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
}

int main(int argc, char *argv[])
{
	int fds[2], status1, status2;
	pid_t p1, p2;

	if (argc != 3) {
		fprintf(stderr, "usage: %s \"command 1\" \"command 2\"\n", argv[0]);
		return 2;
	}
	if (pipe2(fds, O_CLOEXEC) < 0) {
		perror("pipe2");
		return EXIT_FAILURE;
	}
	p1 = start(argv[1], fds[1], STDOUT_FILENO);
	p2 = start(argv[2], fds[0], STDIN_FILENO);
	close(fds[0]);
	close(fds[1]); /* without this line the consumer waits for ever */

	waitpid(p1, &status1, 0);
	waitpid(p2, &status2, 0);
	fprintf(stderr, "statuses: %d %d\n", shell_status(status1), shell_status(status2));
	return shell_status(status2);
}
