# Makefile of lab 00-from-2010.
#   make migrate  convert the kernel configuration of 2010
#   make          build the i686 system with current versions (long)
#   make check    start it and test it automatically
all:
	../11-buildroot/build.sh i686

migrate:
	./migrate-kernel.sh

run:
	./run.sh

check:
	../11-buildroot/test.sh ./run.sh

deps:
	../../scripts/install-deps.sh --labs

.PHONY: all migrate run check deps
