# Makefile of labd. CC, CFLAGS and LDFLAGS come from the build system
# (Buildroot, Yocto) or from the command line; nothing is hard-coded.
CFLAGS ?= -O2 -g
CFLAGS += -std=gnu11 -Wall -Wextra

all: labd

labd: labd.c
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $<

clean:
	rm -f labd

.PHONY: all clean
