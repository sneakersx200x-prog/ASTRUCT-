#!/usr/bin/env python3
"""Every test a file declares was a test that ran.

A test file that stops in the middle reports the tests it reached and says
nothing about the ones after them. `element_summary_pages_test.dart` declares
fifteen tests and the runner reported three: twelve were never created, never
run and never failed, and a suite that reads "4000 passed, 182 failed" says
nothing about them. A test that is not run is not green - it is invisible, and
an invisible test is worse than a red one because nobody goes looking.

So this reads the runner's own report and compares it with the tree:

    flutter test --exclude-tags golden --reporter json > build/test-report.jsonl
    python3 tool/test_census.py --report build/test-report.jsonl

The declared count is read from the source, not from a grep: comments and
string literals are stripped first, because `testWidgets(` inside a doc comment
is prose and inside a string is data. A file tagged `golden` at the top of the
file declares nothing for this run - it is excluded by `--exclude-tags golden`,
and counting its tests would report the whole census as lost - and a test whose
own call carries `tags: 'golden'` is taken off the count for the same reason.

Exit code 1 when a file declares more tests than the runner executed, or when
a test file never reached the runner at all. Both are the same defect: a test
that is not being measured while the summary reads as if it were.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

# A declaration is a call, at the start of a statement: `test(`, `testWidgets(`,
# `testWidgets<...>(`. The lookbehind keeps `_test(` and `.test(` out of it.
_DECL = re.compile(r'(?<![\w.])(test|testWidgets)\s*(?:<[^>()]*>)?\s*\(')
_GOLDEN_FILE = re.compile(r"@Tags\s*\(\s*<String>\s*\[\s*'golden'")
_GOLDEN_CALL = re.compile(r"tags:\s*'golden'|tags:\s*\[\s*'golden'")


def strip_code(source: str) -> str:
    """The source with comments and string literals blanked, offsets kept."""
    out = []
    i = 0
    n = len(source)
    while i < n:
        c = source[i]
        if c == '/' and i + 1 < n and source[i + 1] == '/':
            while i < n and source[i] != '\n':
                out.append(' ')
                i += 1
            continue
        if c == '/' and i + 1 < n and source[i + 1] == '*':
            while i < n and not (source[i] == '*' and i + 1 < n and source[i + 1] == '/'):
                out.append('\n' if source[i] == '\n' else ' ')
                i += 1
            out.append('  ')
            i += 2
            continue
        if c in "'\"":
            quote = c
            # A raw string (r'...') has no escapes; the r is not part of the
            # literal and the quote still ends it.
            triple = source[i:i + 3] == quote * 3
            if triple:
                out.append('   ')
                i += 3
                while i < n and source[i:i + 3] != quote * 3:
                    out.append('\n' if source[i] == '\n' else ' ')
                    i += 1
                out.append('   ')
                i += 3
                continue
            out.append(' ')
            i += 1
            while i < n and source[i] != quote:
                if source[i] == '\\':
                    out.append('  ')
                    i += 2
                    continue
                out.append('\n' if source[i] == '\n' else ' ')
                i += 1
            out.append(' ')
            i += 1
            continue
        out.append(c)
        i += 1
    return ''.join(out)


def declared_in(path: Path) -> tuple[int, int]:
    """(declared for this run, declared as golden)."""
    source = path.read_text(encoding='utf8', errors='replace')
    code = strip_code(source)
    total = len(_DECL.findall(code))
    if _GOLDEN_FILE.search(source):
        return 0, total
    golden = 0
    for match in _DECL.finditer(code):
        # The call's own arguments, up to the end of the line the tag is on:
        # `tags: 'golden'` is written on the last line of the call, and the
        # call is what carries it.
        start = match.start()
        end = code.find('\n)', start)
        chunk = code[start:end if end > 0 else start + 400]
        raw = source[start:end if end > 0 else start + 400]
        if _GOLDEN_CALL.search(chunk) or _GOLDEN_CALL.search(raw):
            golden += 1
    return total - golden, golden


def executed_from(report: Path) -> tuple[dict[str, int], int, int]:
    """(executed per file, passed, failed) from the runner's json report."""
    suites: dict[int, str] = {}
    per_file: dict[str, int] = {}
    passed = failed = 0
    for line in report.read_text(encoding='utf8', errors='replace').splitlines():
        line = line.strip()
        if not line.startswith('{'):
            continue
        try:
            event = json.loads(line)
        except json.JSONDecodeError:
            continue
        kind = event.get('type')
        if kind == 'suite':
            suite = event.get('suite') or {}
            suites[suite.get('id')] = suite.get('path') or ''
        elif kind == 'testDone':
            # A hidden test is the runner's own bookkeeping: a group, a setUp,
            # a load. It is not a test the file declared.
            if event.get('hidden'):
                continue
            test = event.get('test') or {}
            path = suites.get(test.get('suiteID'), '')
            if not path:
                continue
            per_file[path] = per_file.get(path, 0) + 1
            if event.get('result') == 'success' or event.get('skipped'):
                passed += 1
            else:
                failed += 1
    return per_file, passed, failed


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument('--report', required=True, help='the json report of one run')
    parser.add_argument('--root', default='test', help='the directory the tests live in')
    args = parser.parse_args()

    report = Path(args.report)
    if not report.exists():
        print(f'test census: no report at {report} - the run that writes it did not happen')
        return 2

    per_file, passed, failed = executed_from(report)
    root = Path(args.root)
    lost: list[tuple[str, int, int]] = []
    unrun: list[tuple[str, int]] = []
    parser_doubt: list[tuple[str, int, int]] = []
    total_declared = 0
    golden = 0

    for path in sorted(root.rglob('*_test.dart')):
        declared, golden_here = declared_in(path)
        golden += golden_here
        total_declared += declared
        key = str(path).replace('\\', '/')
        ran = per_file.get(key, 0)
        if declared == 0:
            continue
        if ran == 0:
            unrun.append((key, declared))
        elif ran < declared:
            lost.append((key, declared, ran))
        elif ran > declared:
            parser_doubt.append((key, declared, ran))

    print(f'test census: {total_declared} declared, {passed + failed} executed '
          f'({passed} passed, {failed} failed), {golden} golden declarations '
          f'not counted')
    for path, declared, ran in lost:
        print(f'  LOST {path}: declares {declared}, ran {ran} - '
              f'{declared - ran} test(s) never created')
    for path, declared in unrun:
        print(f'  NOT RUN {path}: declares {declared}, the runner never reached it')
    for path, declared, ran in parser_doubt:
        print(f'  DOUBT {path}: the runner ran {ran} and this reads {declared} - '
              f'the count is wrong, not the file')

    if lost or unrun:
        print(f'test census: {len(lost) + len(unrun)} file(s) hold tests nobody ran')
        return 1
    # A file the runner ran MORE tests than this reads is not a lost test: it is
    # a test declared inside a loop, which is one `testWidgets(` call and N
    # tests. The whole tree reads 3807 that way against the runner's 4182, so a
    # doubt is printed and does not fail: the failure is the other direction.
    if parser_doubt:
        print(f'test census: {len(parser_doubt)} file(s) declare fewer than they '
              f'ran - tests declared in a loop, not a lost test')
        return 0
    print('test census: every declared test reached the runner')
    return 0


if __name__ == '__main__':
    sys.exit(main())
