# Makefile of lab 21-security; the C rules are in common/lab.mk.
#   make check       everything that needs no privilege
#   make check-root  capabilities (run it as root in the container)
PROGS  = pages confine rawsock
LDLIBS = -lseccomp
include ../common/lab.mk

check-root: all
	./caps.sh $(BUILD)/rawsock

.PHONY: check-root
