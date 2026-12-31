#!/usr/bin/env python3
"""The baseline tool and the Dart guard must classify the same text the same way.

Two files hold the one rule about Arabic on a source line:

  test/l10n/arabic_scan.dart      the guard that fails the build
  tool/arabic_baseline.py         the tool that writes the file it compares to

They were copied from each other and the copy was not the same rule: Python's
`\\d` matches Arabic-Indic digits and Dart's matches 0-9 only, so the tool
stripped 'cl ٤-٢-١-٢-٤-ج' as a citation and left the line out of the baseline
while the guard counted it. The baseline said 1190, the guard said 1192, and no
regeneration could close the gap.

So this script checks two things and fails loudly on either:

  1. the citation pattern in the two files is the same pattern, after the one
     documented difference (\\d is spelled [0-9] in Python to mean what \\d
     means in Dart);
  2. the samples below classify the same way in both - the samples are the
     shapes the code and the print actually produce, every digit set and every
     letter.

Run: python3 tool/parity_check.py   (from deck/)
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# expected: True when the line's only Arabic is a clause item's letter.
SAMPLES = [
    ("cl 4-2-1-2-4-ج: 300 mm2, set by ", True),
    ("6-8-3-3-1-ب p.6-91: the arrangement in the vertical detail row", True),
    ("6-11-3-2-2-هـ is the same item", True),
    ("4-2-2-7-1-ك is one", True),
    ("4-2-5-1-ج", True),
    # The second spelling of the same letter, and the one that was in the guard
    # and not in the tool: `6-8-3-3-2 (أ)` is how the printed page writes it.
    ("6-8-3-3-2 (أ) is the item", True),
    ("6-8-3-3-2 ( أب) is two letters, not one", False),
    ("mm2", True),
    ("42", True),
    ("4-2-1", True),
    # Arabic-Indic digits in a clause address: the guard does not strip them,
    # because Dart's \d is ASCII. The tool must agree.
    ("cl ٤-٢-١-٢-٤-ج: 300 mm2, set by ", False),
    ("٣-٤-١", False),
    ("٤٢", False),
    ("ب", False),
    ("جدول 2-28", False),
    ("s عند الركيزة | s at support ", False),
]


# The guard's line, as the Dart file may spell it. It was one line and became
# three when the pattern grew a second spelling of the item's letter, and this
# check then said "not where this check looks for it" - red because it could not
# read the file, not because the two rules differed. A reader that cannot find
# the rule says so in words the reader of the gate can act on, and it reads the
# shape the file has now.
DART_DECL = re.compile(
    r"final RegExp _citationLetter = RegExp\(\s*r'((?:[^'\\]|\\.)*)'\s*,?\s*\)",
    re.S,
)


def dart_pattern(source=None):
    text = source if source is not None else (
        ROOT / "test/l10n/arabic_scan.dart").read_text()
    m = DART_DECL.search(text)
    if not m:
        sys.exit("the guard's citation pattern is not where this check looks for it")
    return m.group(1)


PYTHON_DECL = re.compile(
    r"CITATION_LETTER = re\.compile\(\s*r'((?:[^'\\]|\\.)*)'\s*\)",
    re.S,
)


def python_pattern(source=None):
    text = source if source is not None else (
        ROOT / "tool/arabic_baseline.py").read_text()
    m = PYTHON_DECL.search(text)
    if not m:
        sys.exit("the tool's citation pattern is not where this check looks for it")
    return m.group(1)


def to_python(pattern):
    """The guard's pattern, as Python must spell it to mean the same thing.

    Dart's \\d is ASCII and Python's is not. This is the one translation, and it
    is written down here rather than assumed, because assuming it is the bug
    this file exists to catch.
    """
    return pattern.replace(r"\d", "[0-9]")


def canon(pattern):
    """What a pattern matches, ignoring how it is grouped or spelled."""
    p = to_python(pattern).replace("(?:", "")
    return p.replace("(", "").replace(")", "")


def same_rule(dart, py):
    nd, np_ = canon(dart), canon(py)
    return nd == np_, nd, np_


def classifies(pattern, line):
    arabic = re.compile(r"[\u0600-\u06FF]")
    stripped = re.sub(pattern, "", line).replace("\u0640", "")
    return not arabic.search(stripped)


def main():
    dart, py = dart_pattern(), python_pattern()
    ok, nd, np_ = same_rule(dart, py)
    print(f"guard: {dart}")
    print(f"tool : {py}")
    if not ok:
        print(f"\nTHE TWO RULES ARE NOT THE SAME PATTERN\n  guard reads {nd}\n  tool reads  {np_}")
        return 1

    bad = []
    for line, expected in SAMPLES:
        got_dart = classifies(to_python(dart), line)
        got_py = classifies(py, line)
        if got_dart != got_py:
            bad.append((line, "the guard and the tool disagree", got_dart, got_py))
        elif got_dart != expected:
            bad.append((line, "wrong answer", got_dart, expected))

    if bad:
        print(f"\n{len(bad)} sample(s) wrong:")
        for line, why, a, b in bad:
            print(f"  {line!r}: {why} (got {a}, expected {b})")
        return 1

    print(f"\n{len(SAMPLES)} samples, one rule, both readers agree.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
