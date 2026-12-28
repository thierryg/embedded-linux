/*
 * confine.c - restrict the system calls of a program that has been "attacked".
 *
 * The program shows a file, then tries to start a shell, as injected code would do.
 *   confine none      no protection: the shell starts
 *   confine strict    seccomp strict mode: only read, write, exit, sigreturn
 *   confine filter    libseccomp filter: the file is shown, the shell is refused
 *   confine errno     the same filter, but the refused calls return EPERM
 * Strict mode fails with EINVAL when the process already has a filter, for example one
 * installed by Docker or systemd: the result of the call must be checked.
 */
#include <fcntl.h>
#include <linux/seccomp.h>
#include <seccomp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/prctl.h>
#include <sys/syscall.h>
#include <unistd.h>

/* [snippet:filter] */
/* confine() - installs an allow list; everything else gets the action "refused" */
static void confine(uint32_t refused)
{
	static const int allowed[] = {
		SCMP_SYS(read), SCMP_SYS(write), SCMP_SYS(close), SCMP_SYS(fstat),
		SCMP_SYS(newfstatat), SCMP_SYS(brk), SCMP_SYS(exit_group),
	};
	scmp_filter_ctx ctx = seccomp_init(refused);
	int err = ctx ? 0 : -1;

	for (size_t i = 0; !err && i < sizeof(allowed) / sizeof(allowed[0]); i++)
		err = seccomp_rule_add(ctx, SCMP_ACT_ALLOW, allowed[i], 0);
	if (!err)
		err = seccomp_load(ctx);	/* also sets no_new_privs */
	if (err) {
		fprintf(stderr, "seccomp: %s\n", strerror(-err));
		exit(1);			/* never continue without the protection */
	}
	seccomp_release(ctx);
}
/* [/snippet] */

int main(int argc, char **argv)
{
	const char *mode = argc > 1 ? argv[1] : "none";
	char buf[256];
	ssize_t n;
	int fd = open("/proc/self/comm", O_RDONLY);	/* before the restriction */

	if (fd < 0) {
		perror("open");
		return 1;
	}
	if (!strcmp(mode, "strict")) {
		if (syscall(SYS_seccomp, SECCOMP_SET_MODE_STRICT, 0, NULL) != 0) {
			perror("seccomp strict");
			return 2;
		}
	} else if (!strcmp(mode, "filter"))
		confine(SCMP_ACT_KILL_PROCESS);
	else if (!strcmp(mode, "errno"))
		confine(SCMP_ACT_ERRNO(1));		/* EPERM */

	printf("content: ");
	while ((n = read(fd, buf, sizeof(buf))) > 0)
		fwrite(buf, 1, n, stdout);
	close(fd);
	fflush(stdout);

	execl("/bin/sh", "sh", "-c", "echo the shell runs", NULL);
	perror("shell");
	return 0;
}
