#!/usr/bin/env python3
"""The suite's ceiling: one number, and it only goes down.

    python3 tool/suite_ceiling.py <test-output> <suite_ceiling.txt> [suite exit code]

The old gate kept a list of test names that were allowed to fail. A list of
names says "this red is fine", and a red that is fine is a red nobody reads: by
the time this replaced it the file named 113 tests, 85 of the failures were on
it, and 28 of its lines were about tests that had gone green. The list itself
had become a reason for the run to fail.

What decides the run is not the total: it is whether the suite printed a red
that `known-reds.md` does not name. The total is a debt figure - it is printed,
it is expected to come down, and it is not the gate. A gate that fails on the
total asks for the whole debt to be paid before anything merges, which turns the
list into a lock on the branch instead of a guard on it.

Exits 1 when:

  - the suite printed a red that `known-reds.md` does not name - this is the
    verdict: a new red is a red nobody is working on, and a merge that adds one
    fails here,
  - the list cannot be read (a gate with no list measures nothing),
  - the suite exited non-zero and printed no failing test at all (a crash, a
    compile error, a runner that died - none of which is a pass),
  - the ceiling file holds no number (a gate with no number measures nothing).

A number below the ceiling is not an error and is not silently accepted either:
the run prints it, so the next commit can lower the file to it. The names of the
failures are printed too - as work, not as permission.

The key here is `file:line`, and the reason is `known-reds.md`: that list is
written in it, and matching by name printed 125 new and 121 gone on one run -
a number that cannot be true. A name guesses; a position proves.
"""
import os
import re
import sys

FAIL = re.compile(r'^\d+:\d+ \+\d+(?: ~\d+)?(?: -\d+)?: (.*?)(?: \[E\])$')


TALLY = re.compile(r'^\d+:\d+ \+\d+')


LOADING = re.compile(r'^loading (.+?\.dart)$')
WHERE = re.compile(r'^(.*?\.dart): (.*)$')


def failing(path):
    """(file, name) for every [E] the runner printed.

    The log line carries the file, and the file is the half known-reds.md needs:
    a test that failed to load has no stack and no `expect`, so the only place
    its file is written is here. Reading the name and dropping the file is how
    the tool came to print `?` for forty-five reds that had a file all along.
    """
    out = []
    for raw in open(path, encoding='utf-8', errors='replace'):
        m = FAIL.match(raw.rstrip('\n'))
        if not m:
            continue
        body = m.group(1).strip()
        load = LOADING.match(body)
        if load:
            out.append((_rel(load.group(1)), body))
            continue
        where = WHERE.match(body)
        if where:
            out.append((_rel(where.group(1)), where.group(2).strip()))
        else:
            out.append(('', body))
    return out


def _rel(path):
    m = re.search(r'((?:test|integration_test)/.*)$', path)
    return m.group(1) if m else path


KNOWN_HEADING = re.compile(r'^###\s+`((?:test|integration_test)/[^`]+)`')
KNOWN_ROW = re.compile(r'^-\s+`:(\d+|\?)`\s+—\s+(.*)$')


def known_rows(path):
    """known-reds.md as (file -> lines, (file, name) -> line).

    The list is the record of which red is which. A red that is not on it is a
    red nobody is working on, and that - not the total - is what the gate is
    for: the total is a debt figure that only comes down, and a gate that fails
    on the total asks for the whole debt to be paid before anyone can merge,
    which is how a list of 128 known rows becomes a lock on the branch instead
    of a guard on it.

    Matched by `file:line` first, because that is what the list records, and by
    `file` + the test's own name second, because a row whose frame the run could
    not print is written `:?` and a position that is not known is not a red that
    is new.
    """
    lines, names = {}, {}
    cur = None
    for raw in open(path, encoding='utf-8', errors='replace'):
        line = raw.rstrip('\n')
        m = KNOWN_HEADING.match(line)
        if m:
            cur = m.group(1)
            lines.setdefault(cur, set())
            continue
        m = KNOWN_ROW.match(line.strip())
        if m and cur:
            lines[cur].add(m.group(1))
            names[(cur, m.group(2).strip().lower())] = m.group(1)
    return lines, names


FRAME = re.compile(r'((?:test|integration_test)/[\w/.\-]+\.dart)[ :](\d+):\d+')


def frames(json_path):
    """test name -> (file, line), read from the run's JSON stream.

    The log carries a failing test's name and not the frame that threw, and
    known-reds.md is written as `file:line`. Two files describing one red in two
    shapes is how registering a red became a hand copy from one to the other,
    and a hand copy drifts: it was 141 names against 130 rows, and no one could
    say which eleven were new without reading the stacks by eye.

    The frame that threw is the last one in the stack that sits in the test's
    own tree; the frames above it are matcher and flutter_test.
    """
    import json
    suites, names, fails, stacks, out = {}, {}, [], {}, {}
    with open(json_path, encoding='utf-8', errors='replace') as fh:
        for raw in fh:
            raw = raw.strip()
            if not raw:
                continue
            try:
                event = json.loads(raw)
            except ValueError:
                continue
            kind = event.get('type')
            if kind == 'suite':
                suites[event['suite']['id']] = event['suite'].get('path', '')
            elif kind == 'testStart':
                names[event['test']['id']] = event['test'].get('name', '')
            elif kind == 'testDone':
                if event.get('result') == 'failure' and not event.get('hidden'):
                    fails.append(event['testID'])
            elif kind == 'error':
                stacks[event['testID']] = event.get('stackTrace') or ''
    order = {}
    for tid in fails:
        frame = None
        for frame in FRAME.finditer(stacks.get(tid, '')):
            pass
        if frame is not None:
            order.setdefault(names.get(tid, ''), (frame.group(1), int(frame.group(2))))
    return order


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
    # The JSON stream the run also keeps: same reds, with the frame that threw.
    jpath = os.path.splitext(log)[0] + '.json'
    if not os.path.exists(jpath):
        jpath = os.path.join(os.path.dirname(os.path.abspath(log)), 'suite.json')
    where = frames(jpath) if os.path.exists(jpath) else {}
    print(f'suite reds: {n}, ceiling: {ceiling}')
    if not where:
        print(f'no JSON stream beside {log}: the reds are printed as names, and '
              'a name is not a row in known-reds.md')
    # Paired by the test's own name, never by position: the log and the stream
    # do not hold the same number of entries (a file that fails to load prints
    # one [E] and records no test), and a frame printed against the wrong name
    # is worse than no frame - it is a row someone would write down.
    # The list is the verdict. It sits beside the ceiling file, in the package
    # the ceiling describes.
    known_path = os.path.join(
        os.path.dirname(os.path.abspath(ceiling_path)), os.pardir, 'known-reds.md')
    if not os.path.exists(known_path):
        print(f'FAIL: no known-reds.md at {known_path} - the list is the verdict, '
              'and a gate that cannot read it measures nothing')
        return 1
    known_lines, known_names = known_rows(known_path)
    rows = []
    for path, name in failed:
        spot = where.get(name)
        if spot:
            rows.append((spot[0], str(spot[1]), name))
        elif path:
            rows.append((path, '?', name))
        else:
            rows.append(('', '?', name))
    new, seen = [], set()
    for path, line, name in rows:
        hit = line in known_lines.get(path, set())
        if not hit and (path, name.strip().lower()) in known_names:
            hit = True
        if hit:
            print(f'  red: {path}:{line}  {name}')
            seen.add((path, line))
            seen.add((path, known_names.get((path, name.strip().lower()), line)))
        else:
            print(f'  NEW red: {path}:{line}  {name}')
            new.append((path, line, name))
    gone = [(f, l) for f, ls in known_lines.items() for l in ls if (f, l) not in seen]
    for path, line in sorted(gone):
        print(f'  fixed: {path}:{line}  (still on the list: delete the row)')
    print(f'new: {len(new)} · known rows: {sum(len(v) for v in known_lines.values())} '
          f'· absolute: {n} · ceiling indicator: {ceiling}')
    if new:
        print(f'FAIL: {len(new)} red(s) the list does not name - a new red is a red '
              'nobody is working on')
        return 1
    if code != '0' and n == 0:
        print('FAIL: the suite exited non-zero and printed no failing test - a crash, '
              'not a pass')
        return 1
    if n > ceiling:
        print(f'DEBT: {n} absolute, {n - ceiling} over the indicator in '
              f'{ceiling_path} - the indicator only comes down, and it is not the '
              'gate')
    elif n < ceiling:
        print(f'{ceiling - n} under the indicator: lower {ceiling_path} to {n} in the '
              'commit that got there')
    print('OK: no red the list does not name')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
