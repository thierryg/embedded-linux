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

check-book:
	python3 scripts/check_book.py --links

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
	@echo "make check-book  check the code blocks and the web addresses of the book"
	@echo "make deps        install all packages (uses sudo)"
	@echo "make clean       remove generated files (keeps the PDF)"

.PHONY: all pdf toc labs check check-docs check-book deps clean help
