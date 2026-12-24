# Makefile of lab 19-uboot-env: the U-Boot environment, from the factory to Linux.
#   make         build the flash images (and labs 11 and 18 if needed)
#   make run     start the board from its flash
#   make check   automatic test
all:
	./build.sh

run:
	./run.sh

check: all
	./test.sh

deps:
	../../scripts/install-deps.sh --labs

.PHONY: all run check deps
