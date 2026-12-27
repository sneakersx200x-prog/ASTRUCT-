#!/usr/bin/env python3
"""Count the red tests in a suite log, once each.

The apk job prints its failure list twice: once as `!! file_test.dart : name`
and again, a few lines later, as `##[error]  !! file_test.dart : name`. A
counter that counts lines therefore reports every red twice, and the double
disappears only when both copies are in the same log - which is why a number
that looked like 174 was really 135.

So the count is a set of (file, test) pairs, not a number of lines. The
self-test below holds that: a log carrying the same test twice has one red in
it, and a log carrying it twice under two different names has two.

Usage:
    python3 tool/suite_reds.py LOG [--compare OTHER_LOG] [--per-file]
    python3 tool/suite_reds.py --selftest
"""

import argparse
import collections
import re
import sys

# `!! file_test.dart : name` and `!! file_test.dart :: name` both appear; the
# indentation and the `##[error]` prefix in front of them do not matter.
LINE = re.compile(r"!!\s+([A-Za-z0-9_]+_test\.dart)\s*::?\s*(.+?)\s*$")


def reds(path):
    """Every red test in the log, once, keyed by (file, test name)."""
    pairs = set()
    with open(path, encoding="utf-8", errors="replace") as log:
        for line in log:
            m = LINE.search(line)
            if m:
                pairs.add((m.group(1), m.group(2)))
    return pairs


def files(pairs):
    return {f for f, _ in pairs}


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("log", nargs="?", help="the suite log to count")
    ap.add_argument("--compare", help="an older log to compare against")
    ap.add_argument("--per-file", action="store_true", help="print a line per file")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args(argv)

    if args.selftest:
        return selftest()
    if not args.log:
        ap.error("a log is required unless --selftest is given")

    here = reds(args.log)
    print(f"tests {len(here)} · files {len(files(here))}")
    if args.per_file:
        for name, n in sorted(collections.Counter(f for f, _ in here).items()):
            print(f"  {name} {n}")

    if args.compare:
        before = reds(args.compare)
        closed_files = files(before) - files(here)
        still_files = files(before) & files(here)
        new_files = files(here) - files(before)
        closed_tests = before - here
        new_tests = here - before
        print(
            f"vs {args.compare}: files {len(files(before))} -> {len(files(here))}"
            f" · closed {len(closed_files)} · still {len(still_files)}"
            f" · new {len(new_files)}"
        )
        print(
            f"           tests {len(before)} -> {len(here)}"
            f" · closed {len(closed_tests)} · new {len(new_tests)}"
        )
        # A test count that rises while the file count falls is the shape that
        # hid 31 tests inside files that were already red. It is printed, not
        # explained, so it cannot pass unnoticed.
        grew = {
            f: sum(1 for g, _ in here if g == f)
            - sum(1 for g, _ in before if g == f)
            for f in files(here) & files(before)
        }
        grew = {f: d for f, d in grew.items() if d > 0}
        if grew:
            print("  reds added inside files that were already red:")
            for f, d in sorted(grew.items(), key=lambda kv: -kv[1]):
                print(f"    {f} +{d}")
        for name in sorted(new_files):
            print(f"  new file: {name}")
        for name in sorted(closed_files):
            print(f"  closed file: {name}")
    return 0


def selftest():
    """The counter's own test: two copies of one red are one red."""
    import tempfile, os

    def count(text):
        fd, path = tempfile.mkstemp(suffix=".log")
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                f.write(text)
            return reds(path)
        finally:
            os.unlink(path)

    twice = (
        "00:03 +1 -2: Some tests failed.\n"
        "Failing tests:\n"
        "  /w/test/foo_test.dart: a thing that broke\n"
        "  /w/test/bar_test.dart: another thing\n"
        "##[error]  !! foo_test.dart : a thing that broke\n"
        "##[error]  !! bar_test.dart : another thing\n"
    )
    got = count(twice)
    assert len(got) == 2, f"two distinct reds counted as {len(got)}: {got}"

    one_twice = (
        "  !! foo_test.dart : a thing that broke\n"
        "##[error]  !! foo_test.dart : a thing that broke\n"
    )
    got = count(one_twice)
    assert len(got) == 1, f"one red printed twice counted as {len(got)}: {got}"

    same_file_two = (
        "  !! foo_test.dart : first\n"
        "  !! foo_test.dart : second\n"
        "##[error]  !! foo_test.dart : first\n"
        "##[error]  !! foo_test.dart : second\n"
    )
    got = count(same_file_two)
    assert len(got) == 2, f"two reds in one file counted as {len(got)}: {got}"
    assert len(files(got)) == 1, f"one file counted as {len(files(got))}"

    print("suite_reds selftest: 3 cases, all as expected")
    return 0


if __name__ == "__main__":
    sys.exit(main())
