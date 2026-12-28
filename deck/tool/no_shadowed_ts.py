#!/usr/bin/env python3
"""Fail when a Dart file declares a local named `ts`.

`ts` is the text-style helper: `ts(context, size: 13)`. A local called `ts` -
and the shape that did it twice is `final double? ts = ...`, a slab thickness -
turns every `ts(context, ...)` below it into a call on a number, and the
compiler reports the call site rather than the declaration:

    The function can't be unconditionally invoked because it can be 'null'.

That message names the call, not the shadow, and the fix that suggests itself
from it (null-check the receiver at the call site) is wrong. It happened in
beam_extras.dart and again in loads_screen.dart, so this is the check that does
not depend on anyone remembering.

The rule is deliberately narrow: a local named `ts`, in any file under lib/.
Fields and parameters named `ts` are flagged too - they shadow the same helper
inside the body that uses them.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / 'lib'

# `final double? ts = ...`, `double ts;`, `var ts = ...`, `ts = ...` at the
# start of a statement, and a parameter `double? ts`.
PATTERNS = [
    re.compile(r'^\s*(?:final|const|late)?\s*(?:double\??|num\??|var|int\??)\s+ts\s*[;=]'),
    re.compile(r'^\s*ts\s*=(?!=)'),
    re.compile(r'\(\s*(?:double\??|num\??)\s+ts\s*[,)]'),
]


def main() -> int:
    hits = []
    for path in sorted(ROOT.rglob('*.dart')):
        for n, line in enumerate(path.read_text(encoding='utf-8').split('\n'), 1):
            code = line.split('//')[0]
            if any(p.search(code) for p in PATTERNS):
                hits.append((path, n, line.strip()))
    if hits:
        for path, n, line in hits:
            print(f'{path.relative_to(ROOT.parent)}:{n}: a local named ts shadows '
                  f'the style helper - {line}')
        print(f'{len(hits)} declaration(s) of a local `ts`: rename it (slabThickness, '
              f'steelTs) so `ts(context, ...)` stays a call on the helper')
        return 1
    print('ts: no local shadows the style helper')
    return 0


if __name__ == '__main__':
    sys.exit(main())
