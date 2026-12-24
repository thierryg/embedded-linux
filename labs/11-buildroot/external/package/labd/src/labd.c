/*
 * labd.c - status daemon used by the Buildroot lab.
 *
 * A typical small embedded service:
 *   - one thread and one poll() loop; no busy waiting;
 *   - signals arrive as data on a signalfd: SIGHUP reloads the configuration,
 *     SIGTERM and SIGINT stop the program cleanly;
 *   - a timerfd gives the heartbeat, which can blink a LED;
 *   - a TCP socket answers any HTTP request with the state of the board.
 *
 * Usage: labd [configuration-file]
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/signalfd.h>
#include <sys/socket.h>
#include <sys/sysinfo.h>
#include <sys/timerfd.h>
#include <sys/utsname.h>
#include <unistd.h>

/* Settings read from the configuration file. */
struct config {
	int port;       /* TCP port */
	int interval;   /* seconds between two heartbeats */
	char led[256];  /* brightness file, or "" */
};

/* Print an error with the reason in errno, then exit. */
static void die(const char *what)
{
	fprintf(stderr, "labd: %s: %s\n", what, strerror(errno));
	exit(EXIT_FAILURE);
}

/* Read "key=value" lines; keep the defaults for whatever is missing. */
static void load_config(const char *path, struct config *cfg)
{
	char line[300], value[256];
	FILE *f;

	*cfg = (struct config){ .port = 8080, .interval = 5 };
	f = fopen(path, "re");
	if (!f) {
		fprintf(stderr, "labd: %s: %s, using defaults\n", path, strerror(errno));
		return;
	}
	while (fgets(line, sizeof(line), f)) {
		if (sscanf(line, "port=%255s", value) == 1)
			cfg->port = atoi(value);
		else if (sscanf(line, "interval=%255s", value) == 1)
			cfg->interval = atoi(value);
		else if (sscanf(line, "led=%255s", value) == 1)
			snprintf(cfg->led, sizeof(cfg->led), "%s", value);
	}
	fclose(f);
	if (cfg->interval < 1)
		cfg->interval = 1;
	if (cfg->port < 1 || cfg->port > 65535)
		cfg->port = 8080;
}

/* Create the listening socket. */
static int listen_on(int port)
{
	struct sockaddr_in addr = {
		.sin_family = AF_INET,
		.sin_port = htons(port),
		.sin_addr.s_addr = htonl(INADDR_ANY),
	};
	int one = 1;
	int fd = socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC, 0);

	if (fd < 0)
		die("socket");
	setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
	if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0 || listen(fd, 8) < 0)
		die("bind/listen");
	return fd;
}

/* Program the heartbeat timer. */
static void set_interval(int timer, int seconds)
{
	struct itimerspec spec = {
		.it_interval.tv_sec = seconds,
		.it_value.tv_sec = seconds,
	};

	if (timerfd_settime(timer, 0, &spec, NULL) < 0)
		die("timerfd_settime");
}

/* Switch the LED on or off; a missing LED is not an error. */
static void set_led(const char *path, int on)
{
	int fd;

	if (!path[0])
		return;
	fd = open(path, O_WRONLY | O_CLOEXEC);
	if (fd < 0)
		return;
	if (write(fd, on ? "1" : "0", 1) < 0)
		fprintf(stderr, "labd: %s: %s\n", path, strerror(errno));
	close(fd);
}

/* Accept one client, send the status page, close. */
static void serve(int listener, unsigned long long beats)
{
	/* One slow client must not block the daemon for ever. */
	struct timeval limit = { .tv_sec = 2 };
	struct utsname uts;
	struct sysinfo si;
	char request[512], page[512];
	int len, fd = accept4(listener, NULL, NULL, SOCK_CLOEXEC);

	if (fd < 0)
		return;
	setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &limit, sizeof(limit));
	setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &limit, sizeof(limit));
	uname(&uts);
	sysinfo(&si);
	if (read(fd, request, sizeof(request)) > 0) {
		len = snprintf(page, sizeof(page),
			       "HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\n\r\n"
			       "kernel  %s %s\nuptime  %ld s\nfree    %lu KiB\n"
			       "beats   %llu\n",
			       uts.release, uts.machine, si.uptime,
			       (unsigned long)((unsigned long long)si.freeram * si.mem_unit / 1024),
			       beats);
		if (send(fd, page, len, MSG_NOSIGNAL) < 0)
			fprintf(stderr, "labd: send: %s\n", strerror(errno));
	}
	close(fd);
}

int main(int argc, char *argv[])
{
	const char *path = argc > 1 ? argv[1] : "/etc/labd.conf";
	unsigned long long beats = 0, expired;
	struct signalfd_siginfo si;
	struct config cfg, new_cfg;
	sigset_t mask;
	enum { SIGNALS, TIMER, NET };
	struct pollfd fds[3];

	load_config(path, &cfg);

	/* Block the signals first: from now on they are read from the signalfd. */
	sigemptyset(&mask);
	sigaddset(&mask, SIGHUP);
	sigaddset(&mask, SIGTERM);
	sigaddset(&mask, SIGINT);
	sigprocmask(SIG_BLOCK, &mask, NULL);

	fds[SIGNALS] = (struct pollfd){ signalfd(-1, &mask, SFD_CLOEXEC), POLLIN, 0 };
	fds[TIMER] = (struct pollfd){ timerfd_create(CLOCK_MONOTONIC, TFD_CLOEXEC), POLLIN, 0 };
	if (fds[SIGNALS].fd < 0 || fds[TIMER].fd < 0)
		die("signalfd/timerfd");
	fds[NET] = (struct pollfd){ listen_on(cfg.port), POLLIN, 0 };
	set_interval(fds[TIMER].fd, cfg.interval);
	fprintf(stderr, "labd: port %d, heartbeat every %d s\n", cfg.port, cfg.interval);

	for (;;) {
		if (poll(fds, 3, -1) < 0) {
			if (errno == EINTR)
				continue;
			die("poll");
		}
		if (fds[TIMER].revents & POLLIN &&
		    read(fds[TIMER].fd, &expired, sizeof(expired)) == sizeof(expired)) {
			beats += expired;
			set_led(cfg.led, beats & 1);
		}
		if (fds[NET].revents & POLLIN)
			serve(fds[NET].fd, beats);
		if (fds[SIGNALS].revents & POLLIN &&
		    read(fds[SIGNALS].fd, &si, sizeof(si)) == sizeof(si)) {
			if (si.ssi_signo != SIGHUP)
				break;
			load_config(path, &new_cfg);
			if (new_cfg.port != cfg.port) {
				close(fds[NET].fd);
				fds[NET].fd = listen_on(new_cfg.port);
			}
			cfg = new_cfg;
			set_interval(fds[TIMER].fd, cfg.interval);
			fprintf(stderr, "labd: configuration reloaded\n");
		}
	}
	set_led(cfg.led, 0);
	fprintf(stderr, "labd: stopped after %llu heartbeats\n", beats);
	return EXIT_SUCCESS;
}
