/*
 * pages.c - the memory management unit enforces protection by page, not by byte.
 *
 * Changes the rights of a mapping with mprotect(), and catches the faults with a
 * handler to print what the processor refused. Shows that a request for 1024 bytes
 * applies to the whole page, and that data cannot be executed.
 */
#include <setjmp.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

static sigjmp_buf back;

/* fault() - returns to the point saved by try_access() instead of ending the program */
static void fault(int sig)
{
	(void)sig;
	siglongjmp(back, 1);
}

/* try_access() - reads, writes or executes one byte and says whether it was allowed */
static void try_access(const char *what, volatile unsigned char *p, char mode)
{
	if (sigsetjmp(back, 1)) {
		printf("%-34s refused by the MMU\n", what);
		return;
	}
	if (mode == 'r')
		(void)*p;
	else if (mode == 'w')
		*p = 0;
	else
		((void (*)(void))(unsigned long)p)();
	printf("%-34s allowed\n", what);
}

int main(void)
{
	struct sigaction sa = { .sa_handler = fault };
	long page = sysconf(_SC_PAGESIZE);
	unsigned char *m;

	sigaction(SIGSEGV, &sa, NULL);
	sigaction(SIGBUS, &sa, NULL);
	sigaction(SIGILL, &sa, NULL);
	printf("page size: %ld bytes\n", page);

	/* [snippet:protect] */
	m = mmap(NULL, 2 * page, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
	if (m == MAP_FAILED || mprotect(m, 1024, PROT_NONE) != 0) {	/* 1024 bytes asked */
		perror("mmap, mprotect");
		return 1;
	}
	try_access("byte 0", m, 'r');
	try_access("byte 1025, after the 1024 asked", m + 1025, 'r');
	try_access("first byte of the next page", m + page, 'r');
	/* [/snippet] */

	if (mprotect(m, page, PROT_READ) != 0)
		return 1;
	try_access("read-only page: read", m, 'r');
	try_access("read-only page: write", m, 'w');
	try_access("data page: execute", m + page, 'x');
	return 0;
}
