#!/usr/bin/env python3
"""Latin references sitting inside Arabic strings, unisolated.

    python3 tool/arabic_latin_refs.py            # the list, then the totals
    python3 tool/arabic_latin_refs.py --json     # the same, machine-readable
    python3 tool/arabic_latin_refs.py --count    # the totals only

The rule, fixed once and not to be re-argued:

  a string literal that holds Arabic, holds a Latin reference, and carries
  none of the isolate marks U+2066..U+2069.

A Latin reference is either a Latin word of two letters or more (`Eq`, `cl`,
`Table`, `ISO`), or a letter touching a digit or a full stop (`p.6-44`,
`6-35a`, `H_e`). A bare digit with its hyphens - `بند 6-5-1` - is NOT one:
digits and hyphens are direction-neutral and read in the paragraph's own
order, so a clause number alone does not reorder. The Latin letters are what
jump, and they are what this counts.

Two wider numbers are printed for information and are not the list: every
Arabic string carrying any Latin letter at all, and every Arabic string
carrying a reference of any shape. They are context for the size of the
debt, not the debt this file names.

A bilingual label - `داخلي | interior`, `s عند الركيزة | s at support` - is
skipped: the pipe splits the string into an Arabic segment and a Latin one,
and each is read as a whole, so nothing is embedded in anything. A label with
no pipe that mixes the two is in the list.

Comment lines are skipped: a reference in a comment is read by whoever opens
the file, in an editor that lays it out itself.
"""
from __future__ import annotations

import json
import pathlib
import re
import sys

# Arabic prose, not a clause item's own letter. The code prints «(ج)» beside a
# clause number, and one letter is not a sentence: an English line that carries
# one Arabic letter is an English line, and the English is the page's own. A
# string counts as Arabic when Arabic letters are at least 40% of all the
# letters in it - a share, not a presence, because presence cannot tell
# "the section factor of para (هـ)" from a sentence in Arabic.
ARABIC = re.compile(r'[\u0621-\u064A]')
ARABIC_SHARE = 0.40


def _is_arabic(body: str) -> bool:
    letters = ARABIC.findall(body) + re.findall(r'[A-Za-z]', body)
    if not letters:
        return False
    return len(ARABIC.findall(body)) / len(letters) >= ARABIC_SHARE
ISOLATE = re.compile(r'[\u2066-\u2069]|\\u206[6-9]')
# A Dart interpolation is code, not text: ${ltrRefs(x)} renders as whatever the
# call returns, and the call is where the isolation is done. The source text of
# the expression is not what the reader sees, so it is taken out before the
# Latin letters are counted.
INTERPOLATION = re.compile(r'\$\{[^}]*\}|\$[A-Za-z_][A-Za-z0-9_]*')
# An interpolation that opens in one literal and closes in another: a long
# sentence written as adjacent literals splits it, and the rest of the literal
# after the `$` is code. Cutting there is what keeps `${parts.join(` from being
# counted as a reference.
OPEN_INTERPOLATION = re.compile(r'\$\{[^}]*$')
LATIN_WORD = re.compile(r'[A-Za-z]{2,}')
# A Latin letter inside a digit run is a reference whatever punctuation sits
# between them: `p.6-44` and `(8-2-a)` are the same shape of hazard, and a rule
# that only allowed a letter touching a digit missed the second one - the
# integrator's mutation test proved it by removing an isolate from `(8-2-a)`
# and watching the count not move.
LETTER_REF = re.compile(r'(?:[A-Za-z]\.?\s?\d|\d\s?[A-Za-z]|[A-Za-z][\d\s\-–]*\d|\d[\d\s\-–]*[A-Za-z])')
ANY_LATIN = re.compile(r'[A-Za-z]')
ANY_REF = re.compile(r'(?:\d+\s?[-–]\s?\d+|p\.\s?\d+|\bEq\b|\bcl\b|\bTable\b)')
STRING = re.compile(r"'((?:[^'\\]|\\.)*)'|\"((?:[^\"\\]|\\.)*)\"")


def literals(line: str):
    for m in STRING.finditer(line):
        yield m.group(1) if m.group(1) is not None else m.group(2)


def _is_bilingual_pair(body: str) -> bool:
    """Arabic on one side of a pipe and Latin on the other: a label, not a mix."""
    if '|' not in body:
        return False
    left, _, right = body.partition('|')
    return bool(ARABIC.search(left) and not ANY_LATIN.search(INTERPOLATION.sub('', left))
        and ANY_LATIN.search(right) and not ARABIC.search(right)) or bool(
        ARABIC.search(right) and not ANY_LATIN.search(INTERPOLATION.sub('', right))
        and ANY_LATIN.search(left) and not ARABIC.search(left))


def is_reference(body: str) -> bool:
    return bool(LATIN_WORD.search(body) or LETTER_REF.search(body))


def scan(root: pathlib.Path, here: pathlib.Path):
    rows = []
    wide_any_latin = 0
    wide_any_ref = 0
    for path in sorted(root.rglob('*.dart')):
        for number, line in enumerate(path.read_text(encoding='utf-8').splitlines(), 1):
            stripped = line.lstrip()
            if stripped.startswith('//'):
                continue
            for body in literals(line):
                if not body or not _is_arabic(body):
                    continue
                visible = INTERPOLATION.sub('', body)
                if ANY_LATIN.search(visible):
                    wide_any_latin += 1
                if ANY_REF.search(visible):
                    wide_any_ref += 1
                if ISOLATE.search(body):
                    continue
                if _is_bilingual_pair(body):
                    continue
                if not is_reference(OPEN_INTERPOLATION.sub('', INTERPOLATION.sub('', body))):
                    continue
                rows.append({
                    'file': path.relative_to(here).as_posix(),
                    'line': number,
                    'text': body,
                })
    return rows, wide_any_latin, wide_any_ref


def main(argv) -> int:
    # The deck is its own directory inside the repository, so lib/ is beside
    # this file whether the caller stands in deck/ or at the repository root.
    here = pathlib.Path(__file__).resolve().parent.parent
    root = here / 'lib'
    if not root.is_dir():
        print(f'no lib/ beside {here}', file=sys.stderr)
        return 2
    rows, wide_latin, wide_ref = scan(root, here)
    if '--json' in argv:
        print(json.dumps({
            'count': len(rows),
            'wide_any_latin': wide_latin,
            'wide_any_reference': wide_ref,
            'rows': rows,
        }, ensure_ascii=False, indent=2))
        return 0
    if '--count' not in argv:
        for r in rows:
            text = r['text'].replace('\n', ' ')
            print(f"{r['file']}:{r['line']}\t{text}")
        print()
    print(f'latin references inside Arabic, unisolated: {len(rows)}')
    print(f'  for information only - Arabic strings with any Latin letter: {wide_latin}')
    print(f'  for information only - Arabic strings with a reference of any shape: {wide_ref}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main(sys.argv[1:]))
