/* lister.c - prints the number of tracks; built with CMake. */
#include <stdio.h>
#include <track.h>

int main(void)
{
	printf("%d tracks\n", track_count());
	return 0;
}
