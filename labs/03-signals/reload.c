/*
 * reload.c - case study 03, part 2: signals as file descriptors.
 *
 * Usage: reload configuration-file
 *
 * No handler at all: the signals are blocked and read from a signalfd, together
 * with a timerfd, in one poll() loop. Code that reacts to a signal is then
 * ordinary code, free to call any function. Daemon conventions:
 *   SIGHUP             read the configuration file again
 *   SIGTERM or SIGINT  stop cleanly
 * The file holds one number: the period in milliseconds.
 */
#define _GNU_SOURCE
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/signalfd.h>
#include <sys/timerfd.h>
#include <unistd.h>

/* Read the period from the file; keep the old value if it is not valid. */
static int read_period(const char *path, int old)
{
	int ms = 0;
	FILE *f = fopen(path, "re");

	if (!f || fscanf(f, "%d", &ms) != 1 || ms < 10) {
		fprintf(stderr, "reload: invalid configuration, period stays %d ms\n", old);
		ms = old;
	}
	if (f)
		fclose(f);
	return ms;
}

/* Start or restart the periodic timer. */
static void set_period(int fd, int ms)
{
	struct itimerspec t = {
		.it_interval = { ms / 1000, ms % 1000 * 1000000L },
		.it_value = { ms / 1000, ms % 1000 * 1000000L },
	};

	if (timerfd_settime(fd, 0, &t, NULL) < 0)
		perror("timerfd_settime");
	printf("period: %d ms\n", ms);
}

int main(int argc, char *argv[])
{
	struct signalfd_siginfo si;
	struct pollfd fds[2];
	uint64_t expirations;
	long ticks = 0;
	int period;
	sigset_t mask;

	if (argc != 2) {
		fprintf(stderr, "usage: %s configuration-file\n", argv[0]);
		return 2;
	}
	setvbuf(stdout, NULL, _IOLBF, 0);
	sigemptyset(&mask);
	sigaddset(&mask, SIGHUP);
	sigaddset(&mask, SIGTERM);
	sigaddset(&mask, SIGINT);
	sigprocmask(SIG_BLOCK, &mask, NULL);

	fds[0] = (struct pollfd){ signalfd(-1, &mask, SFD_CLOEXEC), POLLIN, 0 };
	fds[1] = (struct pollfd){ timerfd_create(CLOCK_MONOTONIC, TFD_CLOEXEC), POLLIN, 0 };
	if (fds[0].fd < 0 || fds[1].fd < 0) {
		perror("signalfd/timerfd_create");
		return EXIT_FAILURE;
	}
	period = read_period(argv[1], 1000);
	set_period(fds[1].fd, period);

	while (poll(fds, 2, -1) > 0) {
		if (fds[1].revents & POLLIN &&
		    read(fds[1].fd, &expirations, sizeof(expirations)) == sizeof(expirations))
			ticks += expirations;
		if (fds[0].revents & POLLIN && read(fds[0].fd, &si, sizeof(si)) == sizeof(si)) {
			printf("signal %u from PID %u after %ld ticks\n",
			       si.ssi_signo, si.ssi_pid, ticks);
			if (si.ssi_signo != SIGHUP)
				break;
			period = read_period(argv[1], period);
			set_period(fds[1].fd, period);
		}
	}
	printf("clean stop\n");
	return EXIT_SUCCESS;
}
