#!/usr/bin/env python3
"""Every clause address the app cites has a spelling the register knows.

Two files answer two different questions, and they were confused once:

  docs/references/clause-state.tsv   the state of the pages we opened. 63 addresses.
  the scan below                     the addresses lib/**/*.dart actually cites. 583.

An address cited in lib with no row in the register is **not by itself a defect**:
the register only holds clauses whose pages somebody opened, and the app cites
far more clauses than that. This guard does not fail on those 500-odd. What it
fails on is a **near miss**: an address cited in lib that is a digit-permutation
of an address the register does hold. Then one of the two spellings is wrong and
neither file says which.

Why that is the shape of the bug: a register row keyed «8-6-2-2-2» with state
unread sat next to forty-two lib citations of «6-8-2-2-2». Both files looked
populated. Nothing joined them, because the strings differ, and no guard compared
a string in one file against a string in the other.

Every pair is written down in docs/references/citation-waivers.tsv with a verdict.
`--check` fails when a pair is not in that file. A waiver whose pair is gone is
dormant, printed and not fatal: the register moves under it as pages get read, and
a line that outlived its pair waives nothing. Pairs are keyed canonically, so one
line covers the pair whichever side the register happens to hold. A near miss is a prompt for a page, not a verdict. On the first run of this
guard four pairs were marked `suspect` on the reading "one of the two spellings is
wrong". One was: 4-2-2-1-4 against the page's 4-2-1-2-4, a real reversal. The other
three were not - 6-1-7 is clause 6-1 item ي, the letter read as the digit 7, and
renaming it to 6-7-1 would have moved a correct row onto a different clause. So the
verdicts name the shape the pair turned out to have, and `unresolved` is a shape
too. Every one of them is printed on each run.

Usage, from inside deck/:
    python3 tool/gen_cited_addresses.py            # report
    python3 tool/gen_cited_addresses.py --check    # exit 1 on an unwaived pair
"""

from __future__ import annotations

import collections
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DECK = os.path.dirname(HERE)
LIB = os.path.join(DECK, 'lib')
STATE = os.path.join(DECK, 'docs', 'references', 'clause-state.tsv')
WAIVERS = os.path.join(DECK, 'docs', 'references', 'citation-waivers.tsv')

# A clause address as the app writes it: one to five numeric groups. The Arabic
# letter that follows is an item marker and never part of the address, so it is
# folded into the address it marks before anything is compared.
ADDRESS = re.compile(r'(?<![\d.\-])(\d{1,2}(?:-\d{1,3}){1,4})(?:-[أ-ي])?(?![\d])')


def register():
    """address -> state, from the data rows of clause-state.tsv."""
    out = {}
    with open(STATE, encoding='utf-8') as fh:
        for line in fh:
            s = line.rstrip('\n')
            if not s.strip() or s.lstrip().startswith('#'):
                continue
            cells = s.split('\t')
            if len(cells) > 1:
                out[cells[0]] = cells[1]
    return out


def citations():
    """address -> [(path, line)] for every address lib/**/*.dart cites."""
    out = collections.defaultdict(list)
    for root, _dirs, files in os.walk(LIB):
        for name in sorted(files):
            if not name.endswith('.dart'):
                continue
            path = os.path.join(root, name)
            rel = os.path.relpath(path, DECK)
            with open(path, encoding='utf-8') as fh:
                for n, line in enumerate(fh, 1):
                    for m in ADDRESS.finditer(line):
                        out[m.group(1)].append((rel, n))
    return out


def groups(addr):
    return tuple(sorted(addr.split('-')))


def pairs(reg, cited):
    """(cited address, register address) where the digits are the same and the
    order is not, and the cited one has no row of its own."""
    by_digits = collections.defaultdict(list)
    for r in reg:
        by_digits[groups(r)].append(r)
    out = []
    for u in sorted(cited):
        if u in reg:
            continue
        for r in by_digits.get(groups(u), []):
            if r != u:
                out.append((u, r))
    return sorted(out)


def waivers():
    """(cited, register) -> (verdict, why)."""
    out = {}
    if not os.path.exists(WAIVERS):
        return out
    with open(WAIVERS, encoding='utf-8') as fh:
        for line in fh:
            s = line.rstrip('\n')
            if not s.strip() or s.lstrip().startswith('#'):
                continue
            cells = s.split('\t')
            if len(cells) >= 4:
                # keyed canonically, so the same line covers the pair whichever
                # side the register happens to hold
                out[tuple(sorted((cells[0], cells[1])))] = (cells[2], cells[3])
    return out


def main():
    reg = register()
    cited = citations()
    found = pairs(reg, cited)
    waived = waivers()
    unwaived = [p for p in found if tuple(sorted(p)) not in waived]
    dormant = [k for k in waived if k not in {tuple(sorted(p)) for p in found}]
    open_pairs = [p for p in found
                  if waived.get(tuple(sorted(p)), ('',))[0] == 'unresolved']

    print(f'register addresses: {len(reg)}')
    print(f'addresses cited in lib: {len(cited)}')
    print(f'cited and in no register row: {len([a for a in cited if a not in reg])}'
          ' (coverage, not a failure - see the docstring)')
    print(f'near misses: {len(found)}')
    for u, r in found:
        verdict, why = waived.get(tuple(sorted((u, r))), ('UNWAIVED', ''))
        where = cited[u][0]
        print(f'  {u:12s} vs register {r:12s} [{reg[r]:14s}] '
              f'{len(cited[u]):4d}x {where[0]}:{where[1]}  {verdict}')
        if why:
            print(f'      {why}')
    print(f'unresolved: {len(open_pairs)}')
    print(f'dormant waivers: {len(dormant)}')

    if '--check' not in sys.argv:
        return 0
    bad = 0
    for u, r in unwaived:
        where = cited[u][0]
        print(f'RED near miss not in citation-waivers.tsv: {u} (cited '
              f'{len(cited[u])}x, first {where[0]}:{where[1]}) against register '
              f'row {r} [{reg[r]}]', file=sys.stderr)
        bad += 1
    for k in sorted(dormant):
        print(f'note: waiver {k[0]} vs {k[1]} matches no pair on this tree '
              '(dormant, not a failure)')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
