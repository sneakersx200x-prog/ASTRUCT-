#!/usr/bin/env python3
"""Every test the tree declares is a test the runner ran.

    python3 tool/declared_vs_executed.py <json-report> [test-dir]

Why this exists: nine tests in test/report/element_summary_pages_test.dart sat
after a `return` inside a helper, below main(). They were never registered,
never ran, and --plain-name could not find them, because a test that is not
registered cannot be filtered. The analyzer said `dead_code` and the build
passed it.

`dead_code` closes that case and not the class: when the helper is called from
anywhere for any other reason the analyzer sees live code, and the tests inside
it are still never registered. A test skipped by a tag, a test inside a helper
nobody calls, and a test whose file stopped at the third of twelve are the same
kind of hole, and all four have cost this project something.

The comparison is by NAME, not by count. A count of declared against executed
cannot name the test that is missing, and a number that cannot name anything is
the shape of every quiet failure in this repo.

Declared: every literal name handed to test(, testWidgets(, group( is not a
test) in the tree, in file order. A name built by interpolation cannot be read
from the source and is skipped rather than guessed.

Executed: every name the runner reports in its JSON report. Run the suite with
`--file-reporter json:/tmp/suite.json` beside the human reporter, so the same
run feeds both this check and the red list.

Exit 1 when a declared name did not execute, printing the name and the file.
"""
import json
import os
import re
import sys

# test('...'), testWidgets('...'), and the multi-line form where the name sits
# on the next line. Only literal single-quoted names: an interpolated name is
# not a name the runner can be expected to match from the source.
DECLARED = re.compile(
    r"""\btest(?:Widgets)?\s*\(\s*(?:\n\s*)?(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")"""
)


def declared_names(root):
    out = []
    for base, _dirs, files in os.walk(root):
        for f in sorted(files):
            if not f.endswith('_test.dart'):
                continue
            path = os.path.join(base, f)
            try:
                src = open(path, encoding='utf-8', errors='replace').read()
            except OSError:
                continue
            for m in DECLARED.finditer(src):
                name = (m.group(1) if m.group(1) is not None else m.group(2))
                name = name.replace("\\'", "'").replace('\\"', '"')
                if '$' in name:
                    continue  # interpolated: not readable from the source
                out.append((name, os.path.relpath(path, os.path.dirname(root))))
    return out


def executed_names(path):
    seen = set()
    for line in open(path, encoding='utf-8', errors='replace'):
        line = line.strip()
        if not line.startswith('{'):
            continue
        try:
            ev = json.loads(line)
        except ValueError:
            continue
        if ev.get('type') == 'testStart':
            name = (ev.get('test') or {}).get('name')
            if name:
                seen.add(name)
    return seen


def main():
    if len(sys.argv) < 2:
        print('usage: declared_vs_executed.py <json-report> [test-dir]')
        return 2
    report = sys.argv[1]
    root = sys.argv[2] if len(sys.argv) > 2 else 'test'
    if not os.path.isdir(root):
        print(f'::error::no test directory at {root}')
        return 1
    if not os.path.exists(report):
        print(f'::error::no json report at {report}: the suite did not run')
        return 1
    declared = declared_names(root)
    ran = executed_names(report)
    missing = [(n, f) for (n, f) in declared if n not in ran]
    for n, f in missing:
        print(f'::error::declared and never ran: {n} [{f}]')
    print(f'{len(declared)} declared, {len(ran)} executed, {len(missing)} never ran')
    return 1 if missing else 0


if __name__ == '__main__':
    sys.exit(main())
