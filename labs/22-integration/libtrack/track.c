/*
 * track.c - implementation of libtrack.
 *
 * DATADIR comes from the build system: it shows that the prefix is written into the
 * binary, and therefore must be the path on the target.
 */
#include <stddef.h>
#include "track.h"

static const char *const names[] = { "sample", "arpent", "chronos" };

/* track_count() - see track.h */
int track_count(void)
{
	return sizeof(names) / sizeof(names[0]);
}

/* track_name() - see track.h */
const char *track_name(int number)
{
	return number >= 0 && number < track_count() ? names[number] : NULL;
}

/* track_datadir() - see track.h */
const char *track_datadir(void)
{
	return DATADIR;
}
