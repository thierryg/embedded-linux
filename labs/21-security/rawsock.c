/*
 * rawsock.c - try three privileged operations and say which ones are allowed.
 *
 * Opens a raw socket (CAP_NET_RAW), changes the host name (CAP_SYS_ADMIN) and
 * writes a file in /var/cache (a root-owned directory). Used to compare root,
 * a user, file capabilities and the options of a systemd unit.
 */
#include <errno.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

/* report() - prints the result of one operation from its return value and errno */
static void report(const char *what, int result)
{
	printf("%-12s %s\n", what, result < 0 ? strerror(errno) : "allowed");
}

int main(void)
{
	char name[64] = "";

	printf("uid %d\n", (int)getuid());
	report("raw socket", socket(AF_INET, SOCK_RAW, IPPROTO_ICMP));
	gethostname(name, sizeof(name) - 1);
	report("host name", sethostname(name, strlen(name)));	/* same name: no effect */
	report("/var/cache", open("/var/cache/rawsock.txt", O_CREAT | O_WRONLY, 0600));
	return 0;
}
