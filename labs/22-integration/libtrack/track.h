/* track.h - interface of libtrack, a very small library that names music tracks. */
#ifndef TRACK_H
#define TRACK_H

/* track_count() - number of tracks known by the library */
int track_count(void);

/* track_name() - name of a track, or NULL if the number does not exist */
const char *track_name(int number);

/* track_datadir() - directory of the data files, chosen when the library is compiled */
const char *track_datadir(void);

#endif
