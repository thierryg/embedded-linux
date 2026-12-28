# Makefile of lab 22-integration: cross-compilation of several projects, and a bug hunt.
#   make check    build everything for arm64, run it in QEMU, find the three errors
#   make clean    remove build/
all:
	./build.sh build/arm64

check:
	./test.sh

deps:
	../../scripts/install-deps.sh --labs

clean:
	rm -rf build

.PHONY: all check deps clean
