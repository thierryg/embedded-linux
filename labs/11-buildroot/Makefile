# Makefile of lab 11-buildroot.
#   make          build the arm64 system (long: compiles its own toolchain)
#   make run      start it
#   make check    start it and test it automatically
#   make i686     build the i686 system used by lab 00
all:
	./build.sh arm64

i686:
	./build.sh i686

run:
	./run.sh

check:
	./test.sh

deps:
	../../scripts/install-deps.sh --labs

.PHONY: all i686 run check deps
