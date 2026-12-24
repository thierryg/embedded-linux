/*
 * labtest.c - case study 06, part 3: user-space test of /dev/labdev.
 *
 * Checks write(), read(), O_NONBLOCK, poll(), both ioctl() commands, and that a
 * reader really sleeps until another process writes. Exit status 0 on success.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include "labdev.h"

/* Print the result of one check; stop at the first failure. */
static void check(int ok, const char *what)
{
	printf("%s: %s\n", ok ? "ok  " : "FAIL", what);
	if (!ok)
		exit(EXIT_FAILURE);
}

int main(void)
{
	char buf[64], big[8192];
	struct labdev_stats st;
	struct timespec a, b;
	struct pollfd p;
	long ms;
	int fd = open("/dev/labdev", O_RDWR | O_NONBLOCK);

	check(fd >= 0, "open /dev/labdev");
	check(ioctl(fd, LABDEV_CLEAR) == 0, "LABDEV_CLEAR");
	check(read(fd, buf, sizeof(buf)) < 0 && errno == EAGAIN, "empty: read gives EAGAIN");
	check(write(fd, "hello", 5) == 5, "write 5 bytes");
	p = (struct pollfd){ fd, POLLIN | POLLOUT, 0 };
	check(poll(&p, 1, 0) == 1 && p.revents == (POLLIN | POLLOUT), "poll: readable and writable");
	check(ioctl(fd, LABDEV_GET_STATS, &st) == 0 && st.stored == 5, "LABDEV_GET_STATS");
	check(read(fd, buf, sizeof(buf)) == 5 && !memcmp(buf, "hello", 5), "read them back");
	memset(big, 'x', sizeof(big));
	check(write(fd, big, sizeof(big)) == (ssize_t)st.size, "short write when it fills up");
	check(write(fd, "y", 1) < 0 && errno == EAGAIN, "full: write gives EAGAIN");
	check(ioctl(fd, LABDEV_CLEAR) == 0, "clear again");
	check(ioctl(fd, _IO('L', 99)) < 0 && errno == ENOTTY, "unknown ioctl gives ENOTTY");

	/* Blocking mode: the child writes 200 ms later. */
	fcntl(fd, F_SETFL, 0);
	if (fork() == 0) {
		usleep(200000);
		_exit(write(fd, "!", 1) == 1 ? 0 : 1);
	}
	clock_gettime(CLOCK_MONOTONIC, &a);
	check(read(fd, buf, 1) == 1 && buf[0] == '!', "blocking read is woken up");
	clock_gettime(CLOCK_MONOTONIC, &b);
	ms = (b.tv_sec - a.tv_sec) * 1000 + (b.tv_nsec - a.tv_nsec) / 1000000;
	check(ms >= 100, "it slept until the write");
	wait(NULL);
	return EXIT_SUCCESS;
}
