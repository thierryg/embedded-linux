/*
 * sigdemo.c - case study 03, part 1: the three reactions to a signal.
 *
 * Usage: sigdemo [rounds]          (one round lasts one second)
 *
 * SIGUSR1 is caught with sigaction(), SIGUSR2 is ignored, SIGTERM is blocked
 * during a critical section, then delivered. Send signals from another shell:
 *     kill -USR1 PID; kill -USR2 PID; kill -TERM PID
 */
#define _GNU_SOURCE
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <unistd.h>

/* Simple flags and counters: about all a handler may share with the program. */
static volatile sig_atomic_t usr1_count, last_sender, stop;

/* Handler of SIGUSR1: records and returns. printf() is forbidden here. */
static void on_usr1(int sig, siginfo_t *info, void *context)
{
	(void)sig;
	(void)context;
	usr1_count++;
	last_sender = info->si_pid;
}

/* Handler of SIGTERM: asks the main loop to finish. */
static void on_term(int sig)
{
	(void)sig;
	stop = 1;
}

/* Sleep for a given time although signals interrupt nanosleep(). */
static void sleep_ms(long ms)
{
	struct timespec left = { ms / 1000, ms % 1000 * 1000000L };

	while (nanosleep(&left, &left) < 0 && !stop)
		;
}

int main(int argc, char *argv[])
{
	int rounds = argc > 1 ? atoi(argv[1]) : 30;
	struct sigaction usr1 = { .sa_sigaction = on_usr1, .sa_flags = SA_SIGINFO | SA_RESTART };
	struct sigaction ignore = { .sa_handler = SIG_IGN };
	struct sigaction term = { .sa_handler = on_term };
	sigset_t block, old, pending;
	int seen = 0;

	sigemptyset(&usr1.sa_mask);
	sigemptyset(&ignore.sa_mask);
	sigemptyset(&term.sa_mask);
	if (sigaction(SIGUSR1, &usr1, NULL) || sigaction(SIGUSR2, &ignore, NULL) ||
	    sigaction(SIGTERM, &term, NULL)) {
		perror("sigaction");
		return EXIT_FAILURE;
	}
	sigemptyset(&block);
	sigaddset(&block, SIGTERM);
	setvbuf(stdout, NULL, _IOLBF, 0);
	printf("PID %d\n", getpid());

	for (int i = 0; i < rounds && !stop; i++) {
		/* Critical section: SIGTERM must not interrupt it. */
		sigprocmask(SIG_BLOCK, &block, &old);
		sleep_ms(800); /* for example, write a configuration file */
		sigpending(&pending);
		if (sigismember(&pending, SIGTERM))
			printf("SIGTERM is pending; it waits for the end of the section\n");
		sigprocmask(SIG_SETMASK, &old, NULL); /* delivered here */

		if (usr1_count != seen) {
			seen = usr1_count;
			printf("SIGUSR1 received %d time(s), last from PID %d\n",
			       seen, (int)last_sender);
		}
		if (!stop)
			sleep_ms(200);
	}
	printf("%s\n", stop ? "clean stop after SIGTERM" : "end of the demonstration");
	return EXIT_SUCCESS;
}
