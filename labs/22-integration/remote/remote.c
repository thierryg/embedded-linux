/*
 * remote.c - a remote control for a player, with three errors to find (lab 22).
 *
 * Usage: remote DIRECTORY < keys
 * Looks in DIRECTORY/input* for the device called "Lab Remote", as a program looks in
 * /sys/class/input, then obeys the keys n (next), p (previous), q (quit).
 * DO NOT USE AS AN EXAMPLE: the errors are deliberate. hunt.sh corrects them.
 */
#include <dirent.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* The state of the connection to the player */
struct player {
	int track;
	char *status;
};

/* player_open() - allocates a player on its first track */
static struct player *player_open(void)
{
	struct player *p = calloc(1, sizeof(*p));

	if (p)
		p->status = strdup("playing");
	return p;
}

/* player_close() - releases a player and its status */
static void player_close(struct player *p)
{
	printf("closing, status %s\n", p->status);
	free(p->status);
	free(p);
}

/* is_input() - filter of scandir(): keeps input0, input1, ... */
static int is_input(const struct dirent *d)
{
	return strncmp(d->d_name, "input", 5) == 0;
}

/* find_remote() - returns 1 if one of the devices is the remote control */
static int find_remote(const char *directory)
{
	struct dirent **list;
	int found = 0, n = scandir(directory, &list, is_input, alphasort);

	for (int i = 0; i < n; i++) {
		char path[512], name[64] = "";
		FILE *f;

		snprintf(path, sizeof(path), "%s/name", list[i]->d_name);
		free(list[i]);
		f = fopen(path, "r");
		if (!f)
			continue;
		if (fgets(name, sizeof(name), f))
			name[strcspn(name, "\n")] = '\0';
		fclose(f);
		if (strcmp(name, "Lab remote") == 0)
			found = 1;
	}
	if (n >= 0)
		free(list);
	return found;
}

int main(int argc, char **argv)
{
	struct player *p;
	int key;

	if (!find_remote(argc > 1 ? argv[1] : "/sys/class/input")) {
		fprintf(stderr, "no remote control found. Is the driver loaded?\n");
		return 1;
	}
	p = player_open();
	if (!p)
		return 1;
	while ((key = getchar()) != EOF) {
		if (key == 'n')
			printf("track %d\n", ++p->track);
		else if (key == 'p')
			printf("track %d\n", --p->track);
		else if (key == 'q') {
			free(p->status);
			break;
		}
	}
	player_close(p);
	return 0;
}
