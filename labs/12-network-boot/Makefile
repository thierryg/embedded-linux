# Makefile of lab 12-network-boot: network boot (as root; see README.md).
#   make         build
#   make run     start
#   make check   automatic test
all:
	./server.sh start

run:
	./run.sh

check:
	./test.sh

deps:
	../../scripts/install-deps.sh --labs

.PHONY: all run check deps
