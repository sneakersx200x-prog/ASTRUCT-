#!/usr/bin/env python3
"""The suite's ceiling: one number, and it only goes down.

    python3 tool/suite_ceiling.py <test-output> <suite_ceiling.txt> [suite exit code]

The old gate kept a list of test names that were allowed to fail. A list of
names says "this red is fine", and a red that is fine is a red nobody reads: by
the time this replaced it the file named 113 tests, 85 of the failures were on
it, and 28 of its lines were about tests that had gone green. The list itself
had become a reason for the run to fail.

A ceiling says something different, and something true: the suite has this many
reds today, and tomorrow it may have this many or fewer. It is the same shape as
the language guard's per-file ceiling, which works.

Exits 1 when:

  - the suite printed more failures than the ceiling,
  - the suite exited non-zero and printed no failing test at all (a crash, a
    compile error, a runner that died - none of which is a pass),
  - the ceiling file holds no number (a gate with no number measures nothing).

A number below the ceiling is not an error and is not silently accepted either:
the run prints it, so the next commit can lower the file to it. The names of the
failures are printed too - as work, not as permission.
"""
import os
import re
import sys

FAIL = re.compile(r'^\d+:\d+ \+\d+(?: ~\d+)?(?: -\d+)?: (.*?)(?: \[E\])$')


TALLY = re.compile(r'^\d+:\d+ \+\d+')


def failing(path):
    out = []
    for raw in open(path, encoding='utf-8', errors='replace'):
        m = FAIL.match(raw.rstrip('\n'))
        if m:
            out.append(re.sub(r'^.*?\.dart: ', '', m.group(1).strip()))
    return out


def main(argv):
    if len(argv) < 3:
        print('usage: suite_ceiling.py <test-output> <suite_ceiling.txt> [code]')
        return 2
    log, ceiling_path = argv[1], argv[2]
    code = argv[3] if len(argv) > 3 else '0'
    # A cancelled run leaves no log, and a run that never started leaves an
    # empty one. Both are absence, and absence is not zero: a gate that reads a
    # missing log as "no failures" is the gate that let nine cancelled runs in a
    # row look like nine clean ones.
    if not os.path.exists(log):
        print(f'FAIL: no suite log at {log} - a run that did not finish measured nothing')
        return 1
    ran = 0
    for raw in open(log, encoding='utf-8', errors='replace'):
        if TALLY.match(raw):
            ran += 1
    if ran == 0:
        print(f'FAIL: {log} holds no test result at all - a suite that printed '
              'nothing measured nothing, whatever its exit code says')
        return 1
    text = open(ceiling_path, encoding='utf-8').read()
    numbers = re.findall(r'^\s*(\d+)\s*$', text, re.M)
    if not numbers:
        print(f'{ceiling_path} holds no number: a gate with no number measures nothing')
        return 1
    ceiling = int(numbers[0])
    failed = failing(log)
    n = len(failed)
    print(f'suite reds: {n}, ceiling: {ceiling}')
    for name in failed:
        print(f'  red: {name}')
    if n > ceiling:
        print(f'FAIL: {n - ceiling} more red(s) than the ceiling of {ceiling}')
        return 1
    if code != '0' and n == 0:
        print('FAIL: the suite exited non-zero and printed no failing test - a crash, '
              'not a pass')
        return 1
    if n < ceiling:
        print(f'{ceiling - n} under the ceiling: lower {ceiling_path} to {n} in the '
              'commit that got there')
    print('OK: the suite is at or under its ceiling')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
