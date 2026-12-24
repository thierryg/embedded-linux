# Makefile - the book and its labs. "make help" lists the targets.
all: pdf

pdf:
	python3 scripts/build_pdf.py

toc:
	python3 scripts/build_pdf.py --toc

labs:
	$(MAKE) -C labs board check-user check-board

check:
	$(MAKE) -C labs check-user

check-docs:
	python3 scripts/check_docs.py

deps:
	./scripts/install-deps.sh

clean:
	$(MAKE) -C labs clean
	rm -rf book/build

help:
	@echo "make             build embedded-linux.pdf"
	@echo "make toc         update the table of contents in README.md"
	@echo "make labs        build the virtual board, test the labs"
	@echo "make check       test labs 01 to 05 only (fast)"
	@echo "make check-docs  report sources without documentation"
	@echo "make deps        install all packages (uses sudo)"
	@echo "make clean       remove generated files (keeps the PDF)"

.PHONY: all pdf toc labs check check-docs deps clean help
