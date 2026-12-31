#!/usr/bin/env python3
"""Every string a patch hands to tr(), and every key it ships, is in the dictionary.

    python3 tool/keys_in_the_patch_are_in_the_dictionary.py PATCH... [--keys JSON...]

Why this exists: three patches landed tonight cut from the same head, each
carrying a keys file with only the entries it added. A keys file is a delta, not
a snapshot. Applying the later one instead of the union dropped an earlier
patch's key, and nothing failed - the file parsed, the tests that did not touch
that screen passed, and the only sign would have been an English key printed on
an Arabic form. The same class, one step earlier: a patch shipped an enum whose
first label, 'Residential', had no entry anywhere.

Carefulness caught those two. This is the check that stops the next one.

What it reads:

  - every string literal handed to tr() on a line the patch adds. A literal
    built by interpolation is reported, not guessed: it cannot be looked up
    here, and pretending otherwise is the defect this file is about.
  - every key in a --keys JSON file.

What it compares against: the keys of the dictionary in lib/l10n/l10n.dart,
read as the literals that appear before a colon in the map.

It prints how many literals it read, how many keys it was given, and how many
are missing, so a run that read nothing says so instead of passing quietly.
Exit 1 when anything is missing.
"""
import json
import re
import sys

ADDED = re.compile(r'^\+(?!\+\+)')
TR = re.compile(r"""\btr\(\s*""")
LITERAL = re.compile(r"""(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")""")
# Whitespace, including newlines: a name or a sentence written over two lines is
# one string, and reading only the first line of it is the defect that made the
# census accuse 1410 tests of never running.
SPACE = re.compile(r'\s+')
# A key of the dictionary: a quoted literal followed by a colon.
MAP_KEY = re.compile(r"""'((?:[^'\\]|\\.)*)'\s*:""")
DICT = 'lib/l10n/l10n.dart'


def dictionary_keys(path):
    src = open(path, encoding='utf-8', errors='replace').read()
    return {m.group(1).replace("\\'", "'") for m in MAP_KEY.finditer(src)}


def literals(patch):
    """Every literal handed to tr() on a line the patch adds.

    Adjacent literals are one string: a sentence written over two added lines
    reads as one name here, which is what Dart does with it. The added lines are
    joined first, so a literal that continues on the next added line is read
    whole rather than truncated at the line break.
    """
    blob = []
    for raw in open(patch, encoding='utf-8', errors='replace'):
        line = raw.rstrip('\n')
        if ADDED.match(line):
            blob.append(line[1:])
    text = '\n'.join(blob)
    out = []
    for m in TR.finditer(text):
        pos = m.end()
        parts = []
        while True:
            lit = LITERAL.match(text, pos)
            if not lit:
                break
            parts.append(lit.group(1) if lit.group(1) is not None else lit.group(2))
            pos = lit.end()
            space = SPACE.match(text, pos)
            if not space:
                break
            pos = space.end()
        if parts:
            out.append(''.join(parts).replace("\\'", "'").replace('\\"', '"'))
    return out


def main(argv):
    patches = [a for a in argv if not a.startswith('--')]
    keys_files = []
    if '--keys' in argv:
        keys_files = argv[argv.index('--keys') + 1:]
        patches = [a for a in patches if a not in keys_files]
    if not patches and not keys_files:
        print('usage: keys_in_the_patch_are_in_the_dictionary.py PATCH... [--keys JSON...]')
        return 2

    have = dictionary_keys(DICT)
    read = 0
    missing = []
    interpolated = []

    for p in patches:
        for lit in literals(p):
            read += 1
            if '$' in lit:
                interpolated.append((p, lit))
            elif lit not in have:
                missing.append((p, lit))

    given = 0
    for k in keys_files:
        try:
            data = json.load(open(k, encoding='utf-8'))
        except (OSError, ValueError) as e:
            print(f'::error::cannot read keys file {k}: {e}')
            return 1
        for key in data:
            given += 1
            if key not in have:
                missing.append((k, key))

    for where, name in interpolated:
        print(f'::warning::interpolated, cannot be checked here: {name} [{where}]')
    for where, name in missing:
        print(f'::error::not in the dictionary: {name} [{where}]')

    print(f'{read} tr() literals read, {given} keys given, '
          f'{len(missing)} missing, {len(interpolated)} interpolated')
    if read == 0 and given == 0:
        print('::error::read nothing: no tr() literal and no keys file. '
              'A check that reads nothing is not a check')
        return 1
    return 1 if missing else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
