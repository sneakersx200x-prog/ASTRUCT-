#!/usr/bin/env python3
"""The tests a change can reach, so a push does not pay for the whole suite.

The gate runs the whole suite before an APK is built and before anything is
released; that is where a red has to be caught. This tool answers the smaller
question a push asks: which test files can see what I just changed? A test can
see a file it imports, directly or through another import, so the answer is the
transitive closure of each test's imports against the changed paths.

It errs towards the whole suite, never away from it: a change to pubspec, to a
test, to the workflow, to a tool, or to a lib file that more than HUB tests
reach prints every test file. A shorter run is worth having; a red that a
shorter run could not see is not.
"""
import argparse
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.join(ROOT, 'lib')
TEST = os.path.join(ROOT, 'test')
PKG = 'astruct'
HUB = 50

IMPORT = re.compile(r"""^\s*(?:import|export|part)\s+['"]([^'"]+)['"]""", re.M)


def git(*args):
    out = subprocess.run(['git'] + list(args), cwd=ROOT,
                         capture_output=True, text=True)
    if out.returncode != 0:
        raise SystemExit('git %s: %s' % (' '.join(args), out.stderr.strip()))
    return out.stdout


def changed_paths(base, head):
    return [p for p in git('diff', '--name-only', base, head).split('\n') if p]


def imports_of(path):
    try:
        src = open(path, encoding='utf-8', errors='replace').read()
    except OSError:
        return []
    out = []
    for m in IMPORT.finditer(src):
        uri = m.group(1)
        if uri.startswith('package:%s/' % PKG):
            out.append(os.path.join(LIB, uri[len('package:%s/' % PKG):]))
        elif uri.startswith('dart:') or uri.startswith('package:'):
            continue
        elif uri.startswith('.') or uri.startswith('/'):
            out.append(os.path.normpath(os.path.join(os.path.dirname(path), uri)))
    return [p for p in out if p.endswith('.dart') and os.path.exists(p)]


def closure(path, cache, seen=None):
    if path in cache:
        return cache[path]
    seen = seen or set()
    if path in seen:
        return set()
    seen.add(path)
    out = {path}
    for dep in imports_of(path):
        out |= closure(dep, cache, seen)
    cache[path] = out
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--base', required=True)
    ap.add_argument('--head', default='HEAD')
    ap.add_argument('--list', action='store_true', help='print the test paths')
    ap.add_argument('--json', action='store_true')
    ap.add_argument('--out', help='write the answer here, making the directory')
    args = ap.parse_args()

    changed = [os.path.join(ROOT, os.path.relpath(p, 'apps/mobile_app'))
               if p.startswith('apps/mobile_app/') else p
               for p in changed_paths(args.base, args.head)]
    changed_lib = {p for p in changed if p.startswith(LIB + os.sep)}

    # Anything that is not a lib file can change what every test means: the
    # pubspec changes a dependency, a test file is another test's fixture, the
    # workflow changes the command, a tool changes the verdict.
    outside = [p for p in changed if not p.startswith(LIB + os.sep)]

    tests = []
    for dirpath, _dirs, files in os.walk(TEST):
        for f in files:
            if f.endswith('_test.dart'):
                tests.append(os.path.join(dirpath, f))
    tests.sort()

    if outside:
        selected = tests
        why = 'a change outside lib/ (%d path(s)) runs the whole suite' % len(outside)
    else:
        cache = {}
        per_test = {t: closure(t, cache) for t in tests}
        reach = {}
        for t, files in per_test.items():
            for f in files:
                reach[f] = reach.get(f, 0) + 1
        hubs = [f for f in changed_lib if reach.get(f, 0) > HUB]
        if hubs:
            selected = tests
            why = ('%d changed file(s) are reached by more than %d tests, so the '
                   'whole suite runs: %s' % (len(hubs), HUB,
                                             ', '.join(sorted(os.path.basename(h) for h in hubs))))
        else:
            selected = [t for t, files in per_test.items() if files & changed_lib]
            why = '%d changed lib file(s), %d of %d test files reach them' % (
                len(changed_lib), len(selected), len(tests))
            if not selected:
                # A change no test reaches is not a change no test can break:
                # the guards read the tree itself. An empty answer here is the
                # tool failing to see a dependency, not the tree being safe.
                selected = tests
                why = ('%d changed lib file(s) and no test file imports them, '
                       'so the whole suite runs rather than nothing' % len(changed_lib))

    # The tool writes its answer where it is told to, and a caller that has not
    # made the directory is a caller with a bug of its own; the answer still
    # gets written. One missing `mkdir -p` in a workflow cost a run.
    if args.out:
        os.makedirs(os.path.dirname(os.path.abspath(args.out)) or '.', exist_ok=True)

    answer = {'why': why, 'tests': [os.path.relpath(t, ROOT) for t in selected]}
    if args.out:
        import json as _json
        with open(args.out, 'w', encoding='utf-8') as f:
            f.write(_json.dumps(answer))
    if args.json:
        import json
        print(json.dumps(answer))
        return 0
    if args.list:
        for t in selected:
            print(os.path.relpath(t, ROOT))
        return 0
    print(why)
    print(' '.join(os.path.relpath(t, ROOT) for t in selected))
    return 0


if __name__ == '__main__':
    sys.exit(main())
