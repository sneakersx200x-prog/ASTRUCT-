#!/usr/bin/env python3
"""A shot test that saves a project fixes the clock the save is stamped with.

`lib/state/project_store.dart` stamps a save with `saveClock`, and the reason is
written there in full: a screenshot that carries the wall clock is a baseline
that moves on its own. The census goldens changed on every run for exactly that
reason.

The rule existed and nothing enforced it. `slab_full_shot_test.dart` pumped the
shell and compared a picture without touching `saveClock`, and the picture
carried whatever day it was taken on; the omission was found by reading, not by
a check, which means the next one would have been found the same way or not at
all. A rule that lives in a comment is a rule with no reader.

The unit is the file. The clock is set in `setUp` and the picture is taken in a
test, so a file either fixes it for every picture it takes or for none, and a
file-level rule is the one that matches where the fix goes.

The baseline is the files that were in that shape when the guard was written.
It may only shrink: a file that stops offending must be taken out of it, and a
file that starts offending fails here by name. A list that only grows hides the
fixes behind it, and this repository has paid for that twice.

    python3 tool/shot_clock_guard.py          # the check
    python3 tool/shot_clock_guard.py --list   # every offender, baseline or not
"""
import os
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
BASELINE = 'tool/shot_clock_baseline.txt'

# A picture and a shell: the shell is what can save, and a picture is what the
# clock moves. A screen shot that never mounts the shell cannot reach a save.
PICTURE = 'matchesGoldenFile'
SHELL = ('AppShell', 'app_shell')
CLOCK = 'saveClock'

# The other two values a picture can carry that move on their own. The save
# clock was the first one found; the settings footer then turned out to carry the
# build number and the copyright year, and a golden with either of those breaks
# on a release and every January. Same rule, three names: a seam exists for each,
# and a picture test that reaches one has to fix it.
SEAMS = {
    'installedStamp': 'installedStampText',
    'footerYear': 'footerYear',
}


def sources():
    for base, _, files in os.walk(os.path.join(ROOT, 'test')):
        for name in sorted(files):
            if name.endswith('.dart'):
                path = os.path.join(base, name)
                yield os.path.relpath(path, ROOT).replace(os.sep, '/'), path


def offenders():
    out = []
    for rel, path in sources():
        text = open(path, encoding='utf-8', errors='replace').read()
        if PICTURE not in text:
            continue
        # The save clock is only reachable through the shell; the footer's two
        # values are reachable from any page that prints them.
        if any(s in text for s in SHELL) and CLOCK not in text:
            out.append(rel)
            continue
        for reaches, seam in SEAMS.items():
            if reaches in text and seam + ' =' not in text:
                out.append(rel)
                break
    return sorted(out)


def read_baseline():
    path = os.path.join(ROOT, BASELINE)
    try:
        lines = open(path, encoding='utf-8').read().split('\n')
    except FileNotFoundError:
        return []
    return [l.strip() for l in lines if l.strip() and not l.strip().startswith('#')]


def main(argv):
    found = offenders()
    known = read_baseline()
    if '--list' in argv:
        for f in found:
            print('offender: %s' % f)
        print('%d offender(s), %d in the baseline' % (len(found), len(known)))
        return 0

    new = [f for f in found if f not in known]
    fixed = [f for f in known if f not in found]
    if not new and not fixed:
        print('shot clock: %d picture test(s) save through the shell, all of '
              'them fix saveClock (%d in the baseline)' % (len(found) - len(known), len(known)))
        return 0
    for f in new:
        print('::error::%s takes a picture and does not fix a value that moves '
              'on its own (saveClock, installedStampText, footerYear), so the '
              'picture carries the wall clock, the build or the year' % f)
    for f in fixed:
        print('::error::%s is in %s and no longer offends: take it out of the '
              'baseline in the commit that fixed it' % (f, BASELINE))
    print('%d new, %d fixed-and-still-listed' % (len(new), len(fixed)))
    return 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
