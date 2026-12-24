#!/usr/bin/env python3
"""build_pdf.py - convert the Markdown sources of the book to PDF.

Usage: build_pdf.py [-o output.pdf]          the whole book
       build_pdf.py --draft chapter.md...    a quick build of some chapters
                                             (result: book/build/draft.pdf)
       build_pdf.py --toc                    only update the plan in README.md

Pipeline:
  Markdown -> Pandoc + filter.lua -> LaTeX -> LuaLaTeX, BibTeX, MakeIndex -> PDF
Diagrams in book/figures/*.dot are rendered by Graphviz. The listings of the
book are read from labs/, so they are the files that are compiled and tested.
Only the standard library of Python is used.
"""
import argparse
import collections
import concurrent.futures
import os
import pathlib
import re
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
BOOK = ROOT / 'book'
README = ROOT / 'README.md'
TOOLS = ('pandoc', 'lualatex', 'bibtex', 'makeindex', 'dot')


def fail(message):
    """Print an error message and stop."""
    sys.exit(f'build_pdf.py: {message}')


def run(command, log=None, **options):
    """Run a command. On failure, show the useful part of its output and stop."""
    result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, errors='replace', **options)
    if log:
        log.write_text(result.stdout)
    if result.returncode:
        lines = result.stdout.splitlines()
        first = next((i for i, line in enumerate(lines) if line.startswith('!')), None)
        shown = lines[-30:] if first is None else lines[first:first + 10]
        fail(f'{command[0]} failed:\n' + '\n'.join(shown))
    return result.stdout


def render_figures(target):
    """Render every Graphviz file that is newer than its PDF, in parallel."""
    target.mkdir(parents=True, exist_ok=True)
    jobs = []
    for source in sorted((BOOK / 'figures').glob('*.dot')):
        pdf = target / (source.stem + '.pdf')
        if not pdf.exists() or pdf.stat().st_mtime < source.stat().st_mtime:
            jobs.append(['dot', '-Tpdf', str(source), '-o', str(pdf)])
    with concurrent.futures.ThreadPoolExecutor() as pool:
        list(pool.map(run, jobs))


def make_latex(chapters, tex):
    """Convert the chapters to one LaTeX file with Pandoc."""
    run(['pandoc', 'metadata.yaml', *map(str, chapters),
         '--from', 'markdown+smart+raw_tex', '--to', 'latex', '--standalone',
         '--toc', '--top-level-division=chapter', '--natbib',
         '--lua-filter', 'filter.lua', '--include-in-header', 'preamble.tex',
         '--highlight-style', 'tango', '-o', str(tex)],
        cwd=BOOK, env={**os.environ, 'BOOK_LABS': str(ROOT / 'labs')})


def report_problems(log):
    """Print what LaTeX does not treat as an error: references and characters."""
    text = log.read_text(errors='replace').replace('\n', ' ')
    found = collections.Counter(re.findall(
        r"(?:Citation|Reference) `[^']*' .{0,20}undefined|Label `[^']*' multiply defined"
        r"|Missing character: There is no .{1,3} ", text))
    for message, count in found.most_common(30):
        print(f'warning: {message.strip()} ({count})', file=sys.stderr)


def build(chapters, name, output):
    """Build a PDF. LaTeX runs several times: the index and the references need it."""
    directory = BOOK / 'build' / name
    render_figures(directory / 'figures')
    shutil.copy(BOOK / 'references.bib', directory)
    shutil.copy(BOOK / 'index.ist', directory)
    make_latex(chapters, directory / f'{name}.tex')

    def latex():
        """Run LuaLaTeX once."""
        run(['lualatex', '-interaction=nonstopmode', '-halt-on-error', f'{name}.tex'],
            log=directory / f'{name}.out', cwd=directory)

    latex()
    if name == 'book':
        bibtex = run(['bibtex', name], cwd=directory)
        for line in bibtex.splitlines():
            if line.startswith('Warning'):
                print(line, file=sys.stderr)
        latex()
        run(['makeindex', '-q', '-s', 'index.ist', name], cwd=directory)
        latex()
        latex()
        report_problems(directory / f'{name}.log')
    shutil.copy(directory / f'{name}.pdf', output)
    size = output.stat().st_size / 1e6
    pages = re.search(r'Output written on .*?\((\d+)\s+pages', (directory / f'{name}.out').read_text())
    print(f'Built {output} ({pages[1] if pages else "?"} pages, {size:.1f} MB)')


def headings(path):
    """Yield (level, title) for the headings of a chapter, outside code blocks."""
    in_code = False
    for line in path.read_text().splitlines():
        if line.startswith('```'):
            in_code = not in_code
        match = None if in_code else re.match(r'(#{1,2}) (.+)', line)
        if match:
            title = re.sub(r'\s*\{[^}]*\}\s*$', '', match[2])
            yield len(match[1]), title


def table_of_contents():
    """Build the plan of the book from the headings of the chapters."""
    lines, number, appendix = [], 0, False
    letters = iter('ABCDEFGHIJ')
    for path in sorted((BOOK / 'chapters').glob('*.md')):
        part = re.search(r'\\part\{(.+?)\}', path.read_text())
        if part:
            lines += ['', f'### {part[1]}', '']
        if '\\appendix' in path.read_text():
            appendix = True
            lines += ['', '### Appendices', '']
        for level, title in headings(path):
            link = f'book/chapters/{path.name}'
            unnumbered = title in ('Preface', 'Glossary')
            if level == 2:
                if not unnumbered and not appendix:
                    lines.append(f'  - {title}')
            elif unnumbered:
                lines.append(f'- [{title}]({link})')
            elif appendix:
                lines.append(f'- **{next(letters)}.** [{title}]({link})')
            else:
                number += 1
                lines.append(f'- **{number}.** [{title}]({link})')
    lines.append('- Bibliography and index (in the PDF)')
    return '\n'.join(lines).strip()


def update_chapter_numbers():
    """Correct the numbers in links such as [chapter 12](#sec-x) or [12](#ch-y).

    The files are ordered by name, so adding one changes the following numbers.
    """
    paths = sorted((BOOK / 'chapters').glob('*.md'))
    where, number = {}, 0
    for path in paths:
        text = re.sub(r'^```.*?^```', '', path.read_text(), flags=re.S | re.M)
        if '\\appendix' in text:
            break
        for level, title in re.findall(r'^(#{1,4}) (.+)$', text, flags=re.M):
            if level == '#' and '{-' not in title:
                number += 1
            for name in re.findall(r'\{#([\w-]+)', title):
                where[name] = number
    link = re.compile(r'\[((?:[Cc]hapter )?)\d+\]\(#((?:ch|sec)-[\w-]+)\)')
    for path in paths:
        old = path.read_text()
        new = link.sub(lambda m: f'[{m[1]}{where[m[2]]}](#{m[2]})' if m[2] in where else m[0], old)
        if new != old:
            path.write_text(new)
            print(f'{path.name}: chapter numbers updated')


def update_readme():
    """Replace the plan between the two markers of README.md."""
    text = README.read_text()
    new = re.sub(r'(<!-- toc:begin -->\n).*?(\n<!-- toc:end -->)',
                 lambda m: m[1] + '\n' + table_of_contents() + '\n' + m[2], text, flags=re.S)
    if new != text:
        README.write_text(new)
        print('README.md: table of contents updated')


def main():
    """Read the command line and do what it asks."""
    parser = argparse.ArgumentParser(description='Convert the Markdown book to PDF.')
    parser.add_argument('-o', '--output', type=pathlib.Path, default=ROOT / 'embedded-linux.pdf')
    parser.add_argument('--draft', nargs='+', type=pathlib.Path, metavar='CHAPTER')
    parser.add_argument('--toc', action='store_true', help='only update README.md')
    options = parser.parse_args()

    if options.toc:
        update_chapter_numbers()
        update_readme()
        return
    missing = [tool for tool in TOOLS if not shutil.which(tool)]
    if missing:
        fail(f"missing tools: {', '.join(missing)} (run 'make deps')")
    if options.draft:
        chapters = [path.resolve() for path in options.draft]
        build(chapters, 'draft', BOOK / 'build' / 'draft.pdf')
    else:
        update_chapter_numbers()
        chapters = sorted((BOOK / 'chapters').glob('*.md'))
        build(chapters, 'book', options.output.resolve())
        update_readme()


if __name__ == '__main__':
    main()
