#!/usr/bin/env python3
"""What the Arabic in lib/engine actually is: prose, data, or already allowed.

`engine_language_guard_test` answers one question - is this line in the baseline
or not - and that is the right question for a gate. It is the wrong question for
the work of taking the debt down, because "168 lines" says nothing about how
many of them are sentences somebody has to translate. A clause item's letter, a
page reference and an Arabic-Indic digit are all Arabic to a regex and none of
them is prose.

So this reads the same rule the guard reads (`test/l10n/arabic_scan.dart`: a
comment is skipped, a clause number's own letter is not Arabic) and then splits
what is left:

  prose  an Arabic letter survives once citations, clause letters, Arabic-Indic
         digits and the percent sign are taken out. This is a sentence, and it
         needs a key and a reader.
  data   nothing but the citation letters and the Arabic-Indic digits. This is a
         number or a reference wearing Arabic script, and translating it would
         break the reference it is.

and it says whether the line is already in the baseline, because a sentence in
the baseline is still a sentence nobody reads in English - it is only a line the
gate has agreed to stop counting.

    python3 tool/arabic_fresh_report.py            # the whole picture
    python3 tool/arabic_fresh_report.py --fresh    # only what the gate fails on
    python3 tool/arabic_fresh_report.py --json     # for a script
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys

ARABIC = re.compile(r'[\u0600-\u06FF]')
LETTER = re.compile(r'[\u0621-\u064A]')
# A clause's item letter belongs to the clause number: 6-8-3-3-2-أ, 4-2-5-1 (ج).
CITATION = re.compile(r'\d+(?:-\d+)*(?:-[\u0621-\u064A]|\s*\(\s*[\u0621-\u064A]\s*\))')
ITEM = re.compile(r'\bitem\s*[\u0621-\u064A]')
BARE_ITEM = re.compile(r'\(\s*[\u0621-\u064A]\s*\)')
# Arabic-Indic digits, the Arabic decimal separator, the thousands separator and
# the percent sign: a number, not a word.
DIGITS = re.compile(r'[\u0660-\u0669\u06F0-\u06F9\u066B\u066C\u066A]')

DEFAULT_BASELINE = 'test/l10n/engine_arabic_baseline.txt'


def collapse(line: str) -> str:
    return re.sub(r'\s+', ' ', line.strip())


def carries_arabic(line: str) -> bool:
    """True when the guard counts this line: Arabic survives the citations."""
    s = CITATION.sub('', line)
    s = ITEM.sub('', s)
    s = BARE_ITEM.sub('', s)
    s = s.replace('\u0640', '')
    return bool(ARABIC.search(s))


def is_prose(line: str) -> bool:
    """True when the line carries an Arabic letter that is not a citation."""
    s = CITATION.sub('', line)
    s = ITEM.sub('', s)
    s = BARE_ITEM.sub('', s)
    s = DIGITS.sub('', s)
    s = s.replace('\u0640', '')
    return bool(LETTER.search(s))


def load_baseline(path: str) -> set[str]:
    if not os.path.exists(path):
        return set()
    return {l.rstrip('\n') for l in open(path, encoding='utf-8') if l.strip()}


def scan(tree: str, baseline: set[str]):
    rows = []
    root = os.path.join(tree, 'lib', 'engine')
    for base, _, files in os.walk(root):
        for name in sorted(files):
            if not name.endswith('.dart'):
                continue
            path = os.path.join(base, name)
            rel = os.path.relpath(path, tree)
            for n, line in enumerate(open(path, encoding='utf-8').read().split('\n'), 1):
                if line.lstrip().startswith('//'):
                    continue
                if not ARABIC.search(line):
                    continue
                # The guard's own skip: a line whose only Arabic is a clause
                # number's letter is a citation, and the guard does not count
                # it. Counting it here would print a number nobody can match
                # against the gate.
                if not carries_arabic(line):
                    continue
                key = '%s\t%s' % (rel, collapse(line))
                rows.append({
                    'file': rel,
                    'line': n,
                    'text': line.strip(),
                    'kind': 'prose' if is_prose(line) else 'data',
                    'in_baseline': key in baseline,
                })
    return rows


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--tree', default='.', help='the deck directory (default: here)')
    ap.add_argument('--baseline', default=None, help='baseline file (default: %s)' % DEFAULT_BASELINE)
    ap.add_argument('--fresh', action='store_true', help='only the lines the gate fails on')
    ap.add_argument('--json', action='store_true')
    args = ap.parse_args()

    tree = args.tree
    baseline = load_baseline(args.baseline or os.path.join(tree, DEFAULT_BASELINE))
    rows = scan(tree, baseline)
    if args.fresh:
        rows = [r for r in rows if not r['in_baseline']]

    by_file: dict[str, dict[str, int]] = {}
    for r in rows:
        f = by_file.setdefault(r['file'], {'prose': 0, 'data': 0, 'total': 0})
        f[r['kind']] += 1
        f['total'] += 1

    total = {'prose': sum(f['prose'] for f in by_file.values()),
             'data': sum(f['data'] for f in by_file.values()),
             'total': len(rows)}

    if args.json:
        print(json.dumps({'total': total, 'files': by_file, 'lines': rows}, ensure_ascii=False, indent=1))
        return 0

    scope = 'not in the baseline' if args.fresh else 'every Arabic line in lib/engine'
    print('%s: %d lines - %d prose, %d data' % (scope, total['total'], total['prose'], total['data']))
    print()
    print('%5s %5s %5s  %s' % ('prose', 'data', 'total', 'file'))
    for f, c in sorted(by_file.items(), key=lambda kv: -kv[1]['total']):
        print('%5d %5d %5d  %s' % (c['prose'], c['data'], c['total'], f))
    print()
    print('prose is the work: a sentence needs a key and a reader before the gate can come down.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
