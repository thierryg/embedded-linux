# Makefile of lab 17-realtime.
#   make          build latency for the board
#   make check    run it on the standard kernel, then on the PREEMPT_RT kernel
CROSS_COMPILE ?= aarch64-linux-gnu-

all: latency

latency: latency.c
	$(CROSS_COMPILE)gcc -O2 -Wall -Wextra -static -o $@ $< -pthread

check: all
	../common/vm-test.sh test.sh latency
	../common/vm-test.sh -r test.sh latency

deps:
	../../scripts/install-deps.sh --labs

clean:
	rm -f latency

.PHONY: all check deps clean
