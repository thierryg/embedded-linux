# Makefile of lab 18-full-chain: from U-Boot to the application.
#   make         build U-Boot and the disk (and lab 11 the first time: long)
#   make run     switch the board on
#   make check   automatic test of each link
all:
	./build.sh

run:
	./run.sh

check: all
	./test.sh

deps:
	../../scripts/install-deps.sh --labs

.PHONY: all run check deps
