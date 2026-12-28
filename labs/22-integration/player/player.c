/* player.c - prints the tracks of libtrack; built with a plain Makefile. */
#include <stdio.h>
#include <track.h>

int main(void)
{
	for (int i = 0; i < track_count(); i++)
		printf("%d %s\n", i + 1, track_name(i));
	printf("data in %s\n", track_datadir());
	return 0;
}
