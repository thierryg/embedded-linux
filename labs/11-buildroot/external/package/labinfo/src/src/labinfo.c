/*
 * labinfo.c - print how this program was built and where it runs.
 *
 * It answers the first questions asked when a cross-compiled program fails on
 * a board: which architecture, which word size, which C library?
 */
#include "config.h"
#include <features.h>
#include <stdio.h>
#include <sys/utsname.h>
#ifdef HAVE_GNU_GET_LIBC_VERSION
#include <gnu/libc-version.h>
#endif

int main(void)
{
	struct utsname u;

	printf("compiler: gcc %s\n", __VERSION__);
	printf("pointers: %zu bits, %s endian\n", 8 * sizeof(void *),
	       __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ ? "little" : "big");
	/* uClibc also defines __GLIBC__ for compatibility: test it first. */
#if defined(__UCLIBC__)
	printf("C library: uClibc-ng %d.%d.%d\n", __UCLIBC_MAJOR__,
	       __UCLIBC_MINOR__, __UCLIBC_SUBLEVEL__);
#elif defined(HAVE_GNU_GET_LIBC_VERSION)
	printf("C library: glibc %s\n", gnu_get_libc_version());
#else
	printf("C library: neither glibc nor uClibc (musl?)\n");
#endif
	if (uname(&u) == 0)
		printf("kernel: %s %s on %s\n", u.sysname, u.release, u.machine);
	return 0;
}
