/*
 * hello.c - the test program of the toolchain lab.
 *
 * Prints which C library it was compiled for, and calls a few functions so that
 * a static link has something to take from the library.
 */
#include <locale.h>
#include <stdio.h>
#include <time.h>
#include <unistd.h>

int main(void)
{
	time_t now = time(NULL);

	setlocale(LC_ALL, "");
#if defined(__UCLIBC__) /* first: uClibc also defines __GLIBC__ */
	printf("uClibc-ng %d.%d.%d", __UCLIBC_MAJOR__, __UCLIBC_MINOR__, __UCLIBC_SUBLEVEL__);
#elif defined(__GLIBC__)
	printf("glibc %d.%d", __GLIBC__, __GLIBC_MINOR__);
#else
	printf("another C library (musl does not define a macro)");
#endif
	printf(", gcc %s, %zu-bit pointers, PID %d, %s", __VERSION__,
	       8 * sizeof(void *), getpid(), ctime(&now));
	return 0;
}
