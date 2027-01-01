#!/usr/bin/env python3
"""A test that passes while the code is broken is a test that measures itself.

gate_selftest.py asks each text guard to catch a known violation. This asks the
few tests whose silence would be worst: break the thing the test is about, run
it, and fail the run if it stays green. A green run under a mutation that should
break it means the test reads a number it computed itself, not the behaviour it
describes - which is how a card says "all checks pass" over a failing row.

Critical only, by design: three to five entries, the ones where a silent test
would let the app print a pass it cannot support. Every entry names the line it
breaks, so a reader can check the mutation is the real one and not a typo.

    python3 tool/mutation_gate.py [--only name]

It refuses to run on a dirty tree: a mutation that is not restored is a broken
tree, and restoring over somebody's uncommitted work is worse than not running.
"""
import os
import subprocess
import sys

FLUTTER = os.environ.get("FLUTTER", "flutter")

MUTATIONS = [
    {
        "name": "a typed Arabic number stops being normalized",
        "file": "lib/engine/input/tools/number_input.dart",
        "old": "  final text = normalizeNumberText(raw).trim();\n  if (text.isEmpty) return null;",
        "new": "  final text = raw.trim();\n  if (text.isEmpty) return null;",
        "test": "test/screens/arabic_digits_in_every_field_test.dart",
        "why": "every field that types ٦٫٥ reads null, and the field test must say so",
    },
    {
        "name": "the card's verdict counts nothing as not-passing",
        "file": "lib/engine/design/beam/beam_checks.dart",
        "old": "  final int notPassing = fail + review + missing;",
        "new": "  final int notPassing = 0;",
        "test": "test/engine/underdesign_card_test.dart",
        "why": "a card with a failing row prints 'all checks pass'",
    },
    {
        "name": "a section is accepted past its sagging limit",
        "file": "lib/engine/design/beam/beam_design.dart",
        "old": "        final saggingOk = r.muLimBottom >= mu;",
        "new": "        final saggingOk = true;",
        "test": "test/engine/underdesign_card_test.dart",
        "why": "the section search accepts a section that cannot carry the sagging moment",
    },
]


def sh(cmd, cwd):
    return subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)


def main(argv):
    only = None
    if "--only" in argv:
        only = argv[argv.index("--only") + 1]
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if sh(["git", "status", "--porcelain", "--untracked-files=no"], root).stdout.strip():
        print("dirty tree: commit or stash nothing, this needs a clean one")
        return 2
    rows = []
    for m in MUTATIONS:
        if only and only not in m["name"]:
            continue
        path = os.path.join(root, m["file"])
        original = open(path, encoding="utf-8").read()
        if original.count(m["old"]) != 1:
            rows.append((m["name"], "BAD ENTRY", "%d matches for the old text" % original.count(m["old"])))
            continue
        try:
            open(path, "w", encoding="utf-8").write(original.replace(m["old"], m["new"]))
            out = sh([FLUTTER, "test", m["test"]], root)
            passed = "All tests passed" in out.stdout or "+0 -0" in out.stdout
            rows.append((m["name"], "SILENT" if passed else "BITES", m["test"]))
        finally:
            open(path, "w", encoding="utf-8").write(original)
    width = max((len(r[0]) for r in rows), default=8)
    print("%-*s  %-9s %s" % (width, "MUTATION", "VERDICT", "TEST"))
    bad = 0
    for name, v, test in rows:
        print("%-*s  %-9s %s" % (width, name, v, test))
        if v != "BITES":
            bad += 1
    print()
    print("%d of %d critical tests catch the break they are about" % (len(rows) - bad, len(rows)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
