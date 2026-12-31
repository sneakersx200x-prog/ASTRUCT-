#!/usr/bin/env python3
"""The gate's red list: every test still failing, named, with its reason.

    python3 tool/known_reds.py <test-output> <known_reds.txt> [suite exit code]

Reads the expanded reporter output of `flutter test --exclude-tags golden` and
the list in tool/known_reds.txt. Exits 1 when:

  - a test failed and is not named in the list (a new red),
  - a test is named in the list and passes (a line that has earned its exit),
  - the suite exited non-zero and printed no failing test at all (a crash, a
    compile error, a runner that died - none of which is a pass),
  - the suite ran fewer tests than the tree holds (the file states the total it
    was computed on with a `# total: N` line; a short run is a partial run, and
    a partial run that happens to be green is the quietest failure of all).

A line leaves the file in the same commit its test goes green, so the file only
shrinks. Anything the parser cannot read is a new red, never a pass.
"""
import re
import sys

FAIL = re.compile(r'^\d+:\d+ \+\d+(?: ~\d+)?(?: -\d+)?: (.*?)(?: \[E\])$')
TALLY = re.compile(r'^\d+:\d+ \+(\d+)(?: ~(\d+))?(?: -(\d+))?:')


def failing(path):
    out = []
    for raw in open(path, encoding='utf-8', errors='replace'):
        m = FAIL.match(raw.rstrip('\n'))
        if m:
            # The expanded reporter prints the path in front of the name:
            #   16:17 +4017 ~1 -184: .../deck/test/shell/routes_test.dart: a name [E]
            # The list is keyed by the name alone, so the path is not part of it.
            name = re.sub(r'^.*?\.dart: ', '', m.group(1).strip())
            out.append(name)
    return out


def tally(path):
    """Passed, skipped and failed, from the last summary line the run printed."""
    passed = skipped = failed = 0
    for raw in open(path, encoding='utf-8', errors='replace'):
        m = TALLY.match(raw.rstrip('\n'))
        if m:
            passed = int(m.group(1))
            skipped = int(m.group(2) or 0)
            failed = int(m.group(3) or 0)
    return passed, skipped, failed


def total(path):
    """The number of tests the list was computed on, or 0 when it says none."""
    try:
        for raw in open(path, encoding='utf-8'):
            line = raw.strip()
            if line.startswith('# total:'):
                return int(line.split(':', 1)[1].strip())
    except FileNotFoundError:
        pass
    return 0


def listed(path):
    out = {}
    try:
        for raw in open(path, encoding='utf-8'):
            line = raw.strip()
            if not line or line.startswith('#'):
                continue
            name, _, reason = line.partition(' — ')
            out[name.strip()] = reason.strip()
    except FileNotFoundError:
        pass
    return out


def duplicates(path):
    """Names that appear twice: the reporter's name is the key, so a repeat is
    two tests the list cannot tell apart. Refused, never merged."""
    seen = {}
    dups = []
    try:
        for raw in open(path, encoding='utf-8'):
            line = raw.strip()
            if not line or line.startswith('#'):
                continue
            name = line.partition(' — ')[0].strip()
            if name in seen:
                dups.append(name)
            seen[name] = True
    except FileNotFoundError:
        pass
    return dups


def main():
    if len(sys.argv) < 3:
        print('usage: known_reds.py <test-output> <known_reds.txt> [exit code]')
        return 2
    suite = int(sys.argv[3]) if len(sys.argv) > 3 else 0
    failed = failing(sys.argv[1])
    known = listed(sys.argv[2])
    if suite != 0 and not failed:
        print(f'::error::the suite exited {suite} and printed no failing test: '
              'it did not run, and that is not a pass')
        return 1
    expected = total(sys.argv[2])
    passed, skipped, ran_failed = tally(sys.argv[1])
    ran = passed + skipped + ran_failed
    if expected and ran < expected:
        print(f'::error::the suite ran {ran} tests and the tree holds {expected}: '
              'a short run is not a pass')
        return 1
    dups = duplicates(sys.argv[2])
    for n in dups:
        print(f'::error::named twice in tool/known_reds.txt: {n}')
    new = [n for n in failed if n not in known]
    fixed = [n for n in known if n not in failed]
    for n in new:
        print(f'::error::red and not in tool/known_reds.txt: {n}')
    for n in fixed:
        print(f'::error::listed as red and passing now, remove its line: {n}')
    print(f'{len(failed)} failing, {len(known)} listed, {len(new)} new, '
          f'{len(fixed)} to remove')
    return 1 if new or fixed or dups else 0


if __name__ == '__main__':
    sys.exit(main())
