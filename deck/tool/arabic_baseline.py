#!/usr/bin/env python3
"""Rewrite the Arabic guards' baselines from the tree.

The baselines record the Arabic already written into the deck, so the guards
can stop new Arabic without a thousand-line fix in one commit. Their key is the
file and the text of the line, not the line number: a line that moves is the
same sentence, a line whose words change is a new one.

The gate runs `--check`. Rewriting is not a repair step: it makes the reference
agree with whatever the tree holds, so a guard whose baseline is regenerated on
every merge is not a guard. Rewrite only on the user's decision, and say the
reason in the commit message - "the merge brought debt" is not a reason, it is
the defect.

    python3 deck/tool/arabic_baseline.py --check   # the gate
    python3 deck/tool/arabic_baseline.py           # forbidden without a decision

It writes:
    deck/test/l10n/engine_arabic_baseline.txt  lib/engine, which carries no Arabic
"""
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
ARABIC = re.compile(r'[\u0600-\u06FF]')
WS = re.compile(r'\s+')

# A clause item's letter is part of the number it is printed in, not Arabic
# prose: the 2025 code prints «4-2-5-1-ج» and «6-11-3-2-2-هـ», and the letter is
# as much a part of the reference as the hyphen. test/l10n/arabic_scan.dart has
# carried this rule since the guard was written; this tool did not, so it
# reported three citation lines as new Arabic that the test accepts, and a
# `--check` in the gate would have gone red on a clean tree. One rule, one
# implementation of it: the pattern is copied here verbatim.
# The guard's rule, not a copy of half of it: a clause item's letter is
# written `6-8-3-3-2-أ` on one page and `6-8-3-3-2 (أ)` on another, and the
# second spelling arrived in the guard (b0c76123a) and not here - so a line
# the guard accepted as a citation this tool counted as Arabic, and the two
# readers disagreed about the same line.
CITATION_LETTER = re.compile(
    r'[0-9]+(?:-[0-9]+)*(?:-[\u0621-\u064A]|\s*\(\s*[\u0621-\u064A]\s*\))')
TATWEEL = '\u0640'


def only_citation_arabic(text):
    stripped = CITATION_LETTER.sub('', text).replace(TATWEEL, '')
    return not ARABIC.search(stripped)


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
                if only_citation_arabic(text):
                    continue
                rows.add(key(rel, text))
    return sorted(rows)


def write(rel_out, rows):
    out = os.path.join(ROOT, rel_out)
    with open(out, 'w', encoding='utf-8') as f:
        f.write('\n'.join(rows) + '\n')
    print('%s: %d entries' % (rel_out, len(rows)))


BASELINES = [
    ('test/l10n/engine_arabic_baseline.txt', 'lib/engine', []),
]


def read(rel_out):
    try:
        with open(os.path.join(ROOT, rel_out), encoding='utf-8') as f:
            return [l.rstrip('\n') for l in f if l.strip()]
    except FileNotFoundError:
        return []


def check():
    """Report a baseline that no longer matches the tree, and change nothing.

    Regenerating is safe only when the new entries are debt that arrived from a
    merge and not Arabic somebody just typed; the check prints the two sides so
    that judgement can be made by reading, and exits 1 so a script can hold on
    it.
    """
    stale = False
    for rel_out, top, skip in BASELINES:
        found = set(collect(top, skip))
        recorded = set(read(rel_out))
        added = sorted(found - recorded)
        gone = sorted(recorded - found)
        if not added and not gone:
            print('%s: %d entries, current' % (rel_out, len(found)))
            continue
        stale = True
        print('%s: %d new, %d gone' % (rel_out, len(added), len(gone)))
        for k in added:
            print('  new: %s' % k.replace('\t', ' | '))
        for k in gone:
            print('  gone: %s' % k.replace('\t', ' | '))
    return 1 if stale else 0


def main():
    if '--check' in sys.argv[1:]:
        return check()
    write('test/l10n/engine_arabic_baseline.txt',
          collect('lib/engine', []))
    return 0


if __name__ == '__main__':
    sys.exit(main())
