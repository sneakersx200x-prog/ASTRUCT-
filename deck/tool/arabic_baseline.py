#!/usr/bin/env python3
"""Rewrite the Arabic guards' baselines from the tree.

The baselines record the Arabic already written into the deck, so the guards
can stop new Arabic without a thousand-line fix in one commit. Their key is the
file and the text of the line, not the line number: a line that moves is the
same sentence, a line whose words change is a new one.

Run this after a merge that brings new debt into the tree, and say so in the
commit message. Run it with no arguments:

    python3 deck/tool/arabic_baseline.py

It writes:
    deck/test/l10n/arabic_baseline.txt         lib/, outside the dictionary
    deck/test/l10n/engine_arabic_baseline.txt  lib/engine/, outside the dictionary
"""
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
ARABIC = re.compile(r'[\u0600-\u06FF]')
WS = re.compile(r'\s+')


def key(path, line):
    return path + '\t' + WS.sub(' ', line)


def collect(top, skip):
    rows = set()
    for root, _, files in os.walk(os.path.join(ROOT, top)):
        for name in files:
            if not name.endswith('.dart'):
                continue
            full = os.path.join(root, name)
            rel = os.path.relpath(full, ROOT)
            if any(rel.endswith(s) for s in skip):
                continue
            for line in open(full, encoding='utf-8').read().split('\n'):
                text = line.strip()
                if text.startswith('//') or not ARABIC.search(text):
                    continue
                rows.add(key(rel, text))
    return sorted(rows)


def write(rel_out, rows):
    out = os.path.join(ROOT, rel_out)
    with open(out, 'w', encoding='utf-8') as f:
        f.write('\n'.join(rows) + '\n')
    print('%s: %d entries' % (rel_out, len(rows)))


def main():
    write('test/l10n/arabic_baseline.txt',
          collect('lib', ['engine/input/text/l10n.dart', 'lib/wall_guide.dart']))
    write('test/l10n/engine_arabic_baseline.txt',
          collect('lib/engine', ['input/text/l10n.dart']))
    return 0


if __name__ == '__main__':
    sys.exit(main())
