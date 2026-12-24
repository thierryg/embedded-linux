/*
 * fifolog.c - case study 04, part 2: a logger that listens on a named pipe.
 *
 * Usage: fifolog fifo-path log-file max-bytes
 *
 * Unrelated programs, even shell scripts, write lines to the FIFO:
 *     echo "door open" > /run/lab.fifo
 * The logger stamps them and writes them to a file of limited size: when it is
 * full it becomes log-file.0, so the log never fills the flash. Stop: SIGTERM.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

static volatile sig_atomic_t stop;

/* Handler of SIGTERM and SIGINT. */
static void on_stop(int sig)
{
	(void)sig;
	stop = 1;
}

/* Rename the file to file.0 when the limit is reached and start a new one. */
static FILE *rotate(FILE *log, const char *path, long max)
{
	char old[4096];

	if (log && ftell(log) < max)
		return log;
	if (log) {
		fclose(log);
		snprintf(old, sizeof(old), "%s.0", path);
		rename(path, old);
	}
	log = fopen(path, "ae");
	if (!log) {
		perror(path);
		exit(EXIT_FAILURE);
	}
	return log;
}

int main(int argc, char *argv[])
{
	struct sigaction sa = { .sa_handler = on_stop }; /* no SA_RESTART: wake up read() */
	struct timespec now;
	struct stat st;
	char line[512];
	FILE *in, *log;
	int fd;

	if (argc != 4) {
		fprintf(stderr, "usage: %s fifo log max-bytes\n", argv[0]);
		return 2;
	}
	sigemptyset(&sa.sa_mask);
	sigaction(SIGTERM, &sa, NULL);
	sigaction(SIGINT, &sa, NULL);

	if (mkfifo(argv[1], 0620) < 0 && errno != EEXIST) {
		perror(argv[1]);
		return EXIT_FAILURE;
	}
	/*
	 * O_RDWR (a Linux extension for FIFOs) keeps one writer, ourselves:
	 * open() does not block, and read() does not return end-of-file each
	 * time the last client closes the FIFO.
	 */
	fd = open(argv[1], O_RDWR | O_CLOEXEC);
	if (fd < 0 || fstat(fd, &st) < 0 || !S_ISFIFO(st.st_mode) || !(in = fdopen(fd, "r"))) {
		fprintf(stderr, "%s is not a usable FIFO\n", argv[1]);
		return EXIT_FAILURE;
	}
	log = rotate(NULL, argv[2], 0);
	while (!stop && fgets(line, sizeof(line), in)) {
		clock_gettime(CLOCK_MONOTONIC, &now);
		log = rotate(log, argv[2], atol(argv[3]));
		fprintf(log, "[%5ld.%03ld] %s%s", (long)now.tv_sec, now.tv_nsec / 1000000,
			line, strchr(line, '\n') ? "" : "\n");
		fflush(log);
	}
	fclose(log);
	unlink(argv[1]);
	return EXIT_SUCCESS;
}
