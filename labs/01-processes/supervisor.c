/*
 * supervisor.c - case study 01, part 2: a minimal init.
 *
 * Usage: supervisor "command 1" ["command 2"...]
 *
 * Does what BusyBox init does for "respawn" entries: start each command,
 * restart it when it dies (after a delay, to avoid a restart storm), adopt and
 * reap orphans, and stop everything on SIGTERM or SIGINT.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/prctl.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define MAX_SERVICES 16
#define RESPAWN_DELAY 1 /* seconds */

/* One supervised command. */
struct service {
	const char *command;
	pid_t pid;       /* 0 when not running */
	unsigned starts; /* how many times it was started */
};

static struct service services[MAX_SERVICES];
static int nservices;

/* Start a service in its own session, with the default signal settings. */
static void start_service(struct service *s)
{
	sigset_t none;
	pid_t pid = fork();

	if (pid < 0) {
		perror("supervisor: fork");
		return;
	}
	if (pid == 0) {
		/* Blocked signals survive exec: unblock them for the service. */
		sigemptyset(&none);
		sigprocmask(SIG_SETMASK, &none, NULL);
		setsid();
		execl("/bin/sh", "sh", "-c", s->command, (char *)NULL);
		_exit(127);
	}
	s->pid = pid;
	s->starts++;
	printf("supervisor: started \"%s\" (PID %d, start %u)\n", s->command, pid, s->starts);
	fflush(stdout);
}

/* Collect every terminated child; several exits may share one SIGCHLD. */
static void reap(void)
{
	int status, i;
	pid_t pid;

	while ((pid = waitpid(-1, &status, WNOHANG)) > 0) {
		for (i = 0; i < nservices && services[i].pid != pid; i++)
			;
		if (i == nservices) {
			printf("supervisor: reaped orphan %d\n", pid);
		} else {
			services[i].pid = 0;
			printf("supervisor: \"%s\" ended (%s %d)\n", services[i].command,
			       WIFEXITED(status) ? "status" : "signal",
			       WIFEXITED(status) ? WEXITSTATUS(status) : WTERMSIG(status));
		}
		fflush(stdout);
	}
}

/* Ask all services to stop, wait up to 3 s, then kill what is left. */
static void stop_all(const sigset_t *mask)
{
	struct timespec second = { .tv_sec = 1 };
	int i, left, tries;

	for (i = 0; i < nservices; i++)
		if (services[i].pid)
			kill(-services[i].pid, SIGTERM); /* the whole process group */
	for (tries = 0; tries < 3; tries++) {
		reap();
		for (left = i = 0; i < nservices; i++)
			left += services[i].pid != 0;
		if (!left)
			return;
		sigtimedwait(mask, NULL, &second);
	}
	for (i = 0; i < nservices; i++)
		if (services[i].pid)
			kill(-services[i].pid, SIGKILL);
	while (wait(NULL) > 0)
		;
}

int main(int argc, char *argv[])
{
	struct timespec delay = { .tv_sec = RESPAWN_DELAY };
	sigset_t mask;
	int i, sig;

	if (argc < 2 || argc > MAX_SERVICES + 1) {
		fprintf(stderr, "usage: %s \"command\"...\n", argv[0]);
		return 2;
	}
	/* Signals are blocked, then taken one by one with sigtimedwait(). */
	sigemptyset(&mask);
	sigaddset(&mask, SIGCHLD);
	sigaddset(&mask, SIGTERM);
	sigaddset(&mask, SIGINT);
	sigprocmask(SIG_BLOCK, &mask, NULL);
	/* Receive orphans even when we are not PID 1. */
	prctl(PR_SET_CHILD_SUBREAPER, 1);

	for (i = 1; i < argc; i++) {
		services[nservices].command = argv[i];
		start_service(&services[nservices++]);
	}
	for (;;) {
		/* Returns at each signal, or after a quiet second. */
		sig = sigtimedwait(&mask, NULL, &delay);
		reap();
		if (sig == SIGTERM || sig == SIGINT)
			break;
		if (sig < 0 && errno == EAGAIN)
			for (i = 0; i < nservices; i++)
				if (!services[i].pid)
					start_service(&services[i]);
	}
	printf("supervisor: stopping\n");
	stop_all(&mask);
	return EXIT_SUCCESS;
}
