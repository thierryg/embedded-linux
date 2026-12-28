# Makefile of player: CC, CFLAGS, PKG_CONFIG and DESTDIR come from the caller.
CC         ?= cc
PKG_CONFIG ?= pkg-config
PREFIX     ?= /usr
CFLAGS     ?= -O2 -g
CFLAGS     += $(shell $(PKG_CONFIG) --cflags track)
LDLIBS     += $(shell $(PKG_CONFIG) --libs track)

player: player.c
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $< $(LDLIBS)

install: player
	install -D -m 755 player $(DESTDIR)$(PREFIX)/bin/player

clean:
	rm -f player

.PHONY: install clean
