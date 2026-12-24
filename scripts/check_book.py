#!/usr/bin/env python3
"""check_book.py - look for errors in the Markdown sources of the book.

Usage: check_book.py            code blocks: every fence must start its line
       check_book.py --links    also open every web address (needs a network)

A fence preceded by text is not recognized: the block becomes text, and a shell
comment inside it becomes a chapter title. The exit status is 1 for an error.
Sites that refuse automatic programs (403, 429) are only reported.
"""
import argparse
import concurrent.futures
import pathlib
import re
import sys
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
REFUSED = (403, 429)


def bad_fences(path):
    """Return the errors of the code blocks of a chapter."""
    errors, opened = [], 0
    for number, line in enumerate(path.read_text().splitlines(), 1):
        if re.match(r'\s*```', line):
            opened = 0 if opened else number
        elif '```' in line:
            errors.append(f'{path.name}:{number}: text before a code block')
    if opened:
        errors.append(f'{path.name}:{opened}: code block without an end')
    return errors


def addresses():
    """Return the web addresses of the chapters and of the bibliography."""
    found = set()
    for path in (ROOT / 'book/chapters').glob('*.md'):
        found.update(re.findall(r'<(https?://[^>\s]+)>', path.read_text()))
    found.update(re.findall(r'\\url\{([^}]+)\}', (ROOT / 'book/references.bib').read_text()))
    return sorted(found)


def status(url):
    """Return the HTTP status of an address, or the reason of the failure."""
    request = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0 (link check)'})
    try:
        with urllib.request.urlopen(request, timeout=25) as answer:
            return answer.status
    except urllib.error.HTTPError as error:
        return error.code
    except OSError as error:
        return str(error)


def main():
    """Read the command line, print the errors."""
    parser = argparse.ArgumentParser(description='Check the sources of the book.')
    parser.add_argument('--links', action='store_true', help='open every web address')
    options = parser.parse_args()
    errors = []
    for path in sorted((ROOT / 'book/chapters').glob('*.md')):
        errors += bad_fences(path)
    if options.links:
        urls = addresses()
        with concurrent.futures.ThreadPoolExecutor(8) as pool:
            for url, result in zip(urls, pool.map(status, urls)):
                if result in REFUSED:
                    print(f'not verified ({result}): {url}')
                elif result != 200:
                    errors.append(f'{result}: {url}')
        print(f'{len(urls)} addresses opened')
    print('\n'.join(errors) or 'no error')
    return bool(errors)


if __name__ == '__main__':
    sys.exit(main())
