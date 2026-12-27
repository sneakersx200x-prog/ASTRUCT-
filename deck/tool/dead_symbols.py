#!/usr/bin/env python3
"""Which public things in the engine does nothing call?

A symbol with no reference in lib is one of four things, and only one of them is
a bug. The distinction is the whole point of this script:

  live                   something in lib calls it
  DEAD                   nothing in lib, nothing in test, no decision recorded
  decided                nothing in lib, and its comment says it is not wired
  TESTED BUT UNCALLED    nothing in lib, and a test measures it

The last one is the dangerous one. The suite is green, the number is green, and
the work is not in the program. combination_engine was exactly this for months:
654 lines, two tests, no caller.

This prints. It is not a gate. When every row is live or decided, it can become
one.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.join(ROOT, 'lib')
TEST = os.path.join(ROOT, 'test')

DECISION = re.compile(r'TODO|not implemented|not wired|not yet|unimplemented|'
                      r'مش منفذ|مش موصول|لسه', re.I)
CLASS = re.compile(r'^(?:abstract\s+|sealed\s+|final\s+|base\s+)*class\s+([A-Z]\w*)', re.M)
FUNC = re.compile(r'^(?:[A-Za-z_][\w<>?,.\s]*\s+)?([a-z_]\w*)\s*\(', re.M)


def dart_files(base):
    for dirpath, _, names in os.walk(base):
        for n in names:
            if n.endswith('.dart'):
                yield os.path.join(dirpath, n)


def main():
    lib_files = list(dart_files(LIB))
    test_files = list(dart_files(TEST))
    lib_src = {p: open(p, encoding='utf-8', errors='replace').read() for p in lib_files}
    test_src = {p: open(p, encoding='utf-8', errors='replace').read() for p in test_files}

    rows = []
    for path, src in lib_src.items():
        if '/engine/' not in path.replace(os.sep, '/'):
            continue
        decls = [(m.group(1), m.start()) for m in CLASS.finditer(src)]
        decls += [(m.group(1), m.start()) for m in FUNC.finditer(src)]
        for name, _ in decls:
            if name in ('if', 'for', 'while', 'switch', 'return', 'catch'):
                continue
            pat = re.compile(r'\b' + re.escape(name) + r'\b')
            lib_refs = sum(len(pat.findall(s)) for s in lib_src.values()) - 1
            test_refs = sum(len(pat.findall(s)) for s in test_src.values())
            if lib_refs > 0:
                continue
            decided = bool(DECISION.search(src))
            if test_refs > 0:
                verdict = 'TESTED BUT UNCALLED'
            elif decided:
                verdict = 'decided'
            else:
                verdict = 'DEAD'
            rows.append((verdict, name, os.path.relpath(path, ROOT), test_refs))

    order = {'TESTED BUT UNCALLED': 0, 'DEAD': 1, 'decided': 2}
    rows.sort(key=lambda r: (order[r[0]], r[1]))
    counts = {}
    for v, *_ in rows:
        counts[v] = counts.get(v, 0) + 1
    print(f'{len(rows)} public symbols in lib/engine with no reference in lib')
    for v in order:
        print(f'  {v:22s} {counts.get(v, 0)}')
    print()
    for v, name, path, t in rows:
        print(f'{v:22s} {name:34s} {path}  (test refs {t})')
    return 0


if __name__ == '__main__':
    sys.exit(main())
