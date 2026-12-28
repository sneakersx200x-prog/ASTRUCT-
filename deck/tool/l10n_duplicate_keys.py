#!/usr/bin/env python3
"""Fail when one const map in the dictionary carries the same key twice.

A duplicate key in a const map is not a warning: the map literal stops
compiling, and every file that reaches l10n stops with it. The analyzer does
say so - but only when l10n.dart is in the set it is asked about, and a run
that analyzes the files somebody touched never asks. This is the check that
does not depend on anyone remembering.

Keys are read per map: the file holds several, and the same key in two
different maps is two entries, not a duplicate.
"""
import re
import sys
from pathlib import Path

DEFAULT = Path(__file__).resolve().parent.parent / 'lib' / 'l10n' / 'l10n.dart'
PATH = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT
MAP_START = re.compile(r'^const Map<String, String> (\w+) = \{')
KEY = re.compile(r"^  '((?:[^'\\]|\\.)*)':")


def main() -> int:
    text = PATH.read_text(encoding='utf-8').split('\n')
    problems = []
    current = None
    seen = {}
    for n, line in enumerate(text, start=1):
        m = MAP_START.match(line)
        if m:
            current = m.group(1)
            seen = {}
            continue
        if current is None:
            continue
        if line.startswith('};'):
            current = None
            continue
        k = KEY.match(line)
        if not k:
            continue
        key = k.group(1)
        if key in seen:
            problems.append((current, key, seen[key], n))
        else:
            seen[key] = n
    if problems:
        for name, key, first, again in problems:
            print(f"l10n: '{key}' is in {name} twice: line {first} and line {again}")
        print(f"l10n: {len(problems)} duplicate key(s) - a const map with one does not compile")
        return 1
    print('l10n: no duplicate keys')
    return 0


if __name__ == '__main__':
    sys.exit(main())
