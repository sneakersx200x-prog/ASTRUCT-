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

A name split across adjacent literals is one name, not the first line of one.
    testWidgets('the panel typed on the screen is in the file after a reopen, '
        'and the design off it is the engine\'s own', ...)
The first version of this check read only the first literal, so every such test
was declared under a truncated name, could never match the runner, and was
reported as "declared and never ran". On ccc42c91a that was 1410 of 4026 - a
third of the tree accused of not running, by a parser that could not read past
a line break. The instrument was the defect, not the suite. Adjacent literals
are concatenated here, which is what Dart does with them.

Two more things this check holds, both learned the same way:

  - The comparison is by name, and a name can be shared. `a page` is declared
    twice in the literals of `host_direction_guard_test.dart` and also runs as a
    real test elsewhere, so a false declaration was matched to a real execution
    and never reported. A guard that reports eleven false failures is visible; a
    guard that reports none while reading something that is not there is blind,
    and blindness is the harder fault to notice. The name is what the reporter
    gives for every test; see the note on positions below for why the file and
    line cannot replace it yet.
  - Positions are not a usable key. The JSON reporter does carry `url` and
    `line` on every testStart, and for a plain `test()` the line is the `test(`
    line itself. But `testWidgets` reports `widget_tester.dart` as the url and
    the framework's own line: of the 5722 testStart entries in the run measured
    for fa2db3f73, 3853 named the file that declares them, 862 named
    `widget_tester.dart`, 916 were file loads and 91 were `(tearDownAll)`
    callbacks - so 862 real tests have no position at all. Matching on
    (file, line) was tried and produced 261 false "never ran" across 54 files,
    because a screen test can never match its own declaration line.

  The key here is the NAME, and the reason is the 862: a screen test has no
  position to match on, so the name is the only thing every test has. It is not
  a preference - it is what the reporter leaves usable.

  - A "loading <path>" entry in the JSON report is a file being loaded, not a
    test being run. It is not counted as an execution; a file that declares
    tests and produces no execution is named as a load failure instead, because
    that is the one case where a whole file's tests silently do not exist.
  - Executed can be larger than declared, and that is not a contradiction: one
    declaration inside a `for` loop runs many times, and a name built by
    interpolation is executed but cannot be read from the source. So the count
    check is one-directional - fewer executions than declarations is a short
    run - and the name comparison carries the rest.
"""
import json
import os
import re
import sys

# test('...') and testWidgets('...'), with the name allowed to continue over
# adjacent literals. A name built by interpolation is not a name the runner can
# be expected to match from the source, so it is skipped rather than guessed.
CALL = re.compile(r"""\btest(?:Widgets)?\s*\(\s*""")
LITERAL = re.compile(r"""(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")""")
SKIP = re.compile(r"""\s+|//[^\n]*\n""")


TAGS = re.compile(r"""^@Tags\(\s*(?:<String>\s*)?\[([^\]]*)\]\s*\)""", re.M)

# Every string literal in the source, so a `test(` quoted inside a fixture is not
# read as a declaration. `host_direction_guard_test.dart` keeps sample tests in
# its own literals to prove the rule can say no, and warns in a comment that
# reading them would make the guard its own first offender. It was: the check
# reported the fixture's `test('an engine', ...)` as a test that never ran.
STRING = re.compile(
    r"'''(?:\\.|[^\\])*?'''"
    r'|"""(?:\\.|[^\\])*?"""'
    r"|'(?:\\.|[^'\\\n])*'"
    r'|"(?:\\.|[^"\\\n])*"',
    re.S)

# The tags a single test carries: `}, tags: 'golden');` or `tags: ['a', 'b']`.
TAG_ON_CALL = re.compile(r"""tags\s*:\s*(?:'([^']*)'|"([^"]*)"|\[([^\]]*)\])""")


def literal_spans(src):
    """Every string literal as (start, end)."""
    return [(m.start(), m.end()) for m in STRING.finditer(src)]


def inside_literal(pos, spans):
    for start, end in spans:
        if start <= pos < end:
            return True
        if start > pos:
            break
    return False


def call_end(src, pos, jump):
    """The index just past the `)` closing the call whose `(` follows pos."""
    i = pos
    depth = 1  # CALL has already consumed the opening `(`
    opened = True
    while i < len(src):
        if i in jump:
            i = jump[i]
            continue
        c = src[i]
        if c == '(':
            depth += 1
            opened = True
        elif c == ')':
            depth -= 1
            if opened and depth == 0:
                return i + 1
        i += 1
    return len(src)


def call_tags(span):
    out = set()
    for m in TAG_ON_CALL.finditer(span):
        raw = m.group(1) or m.group(2) or m.group(3) or ''
        for part in raw.split(','):
            part = part.strip().strip("'\"")
            if part:
                out.add(part)
    return out


def file_tags(src):
    """The tags a file declares at the top, which the runner applies to every test in it."""
    out = set()
    for m in TAGS.finditer(src):
        for part in m.group(1).split(','):
            part = part.strip().strip("'\"")
            if part:
                out.add(part)
    return out


def declared_names(root, excluded=frozenset()):
    out = []
    skipped_files = []
    for base, _dirs, files in os.walk(root):
        for f in sorted(files):
            if not f.endswith('_test.dart'):
                continue
            path = os.path.join(base, f)
            try:
                src = open(path, encoding='utf-8', errors='replace').read()
            except OSError:
                continue
            if excluded and (file_tags(src) & set(excluded)):
                # The runner was told to leave this tag out, so every test in this
                # file is excluded by instruction, not missing. Counting them as
                # "declared and never ran" is how the gate reported 126 files that
                # had run nothing when the suite had simply been asked to skip them.
                skipped_files.append(os.path.relpath(path, os.path.dirname(root)))
                continue
            for name in names_in(src, excluded):
                if '$' in name:
                    continue  # interpolated: not readable from the source
                out.append((name, os.path.relpath(path, os.path.dirname(root))))
    return out


def names_in(src, excluded=frozenset()):
    """The literal names handed to test( and testWidgets(, in source order.

    A name written as adjacent literals is one name: the call is read to the
    comma, concatenating every literal before it. That is what Dart does with
    them, and reading only the first one is what made this check accuse 1410
    tests of never running when the suite had run them.
    """
    out = []
    spans = literal_spans(src)
    jump = {a: b for a, b in spans}
    for m in CALL.finditer(src):
        if inside_literal(m.start(), spans):
            continue  # a test-shaped string in a fixture is not a declaration
        pos = m.end()
        parts = []
        while True:
            lit = LITERAL.match(src, pos)
            if not lit:
                break
            parts.append(lit.group(1) if lit.group(1) is not None else lit.group(2))
            pos = lit.end()
            while True:
                skip = SKIP.match(src, pos)
                if not skip:
                    break
                pos = skip.end()
        if not parts:
            continue
        if excluded:
            # The tag is on the test, not on the file: `--exclude-tags golden`
            # leaves this one out by instruction, so it is not missing. Ten of
            # the eleven the gate accused were individually tagged this way.
            end = call_end(src, m.end(), jump)
            if call_tags(src[m.end():end]) & set(excluded):
                continue
        out.append(''.join(parts).replace("\\'", "'").replace('\\"', '"'))
    return out


def executed_names(path):
    """Every test name the runner started, and every file it started loading.

    A "loading <path>" entry is the runner opening a file, not running a test
    in it. Counting those as executions made the executed total larger than the
    tree and hid the real question, which is which declared name never ran.
    """
    seen = set()
    matchable = set()
    loading = set()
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
            if not name:
                continue
            if name.startswith('loading '):
                loading.add(name[len('loading '):])
            elif name.endswith('(tearDownAll)'):
                # The runner reports a file's teardown callback as a testStart
                # named "(tearDownAll)", or "<group> (tearDownAll)". It is not a
                # test and cannot be declared, so counting it as an execution
                # only ever lets a missing declaration be matched to nothing.
                # 91 of the 1007 entries with no url in the run measured for
                # fa2db3f73 were these; the other 916 were file loads.
                continue
            else:
                seen.add(name)
                # The JSON reporter composes a test's name as its group
                # descriptions followed by the test's own name:
                #   "a number cannot exist without its clause and page a computed answer carries both"
                # The tree declares only the last part. Every suffix after a space
                # is therefore a name the source can declare, and the comparison
                # has to be made against those or every grouped test is reported
                # as never run - which is what 1152 of 3896 were.
                parts = name.split(' ')
                for i in range(1, len(parts)):
                    matchable.add(' '.join(parts[i:]))
    return seen | matchable, loading, seen


def main():
    if len(sys.argv) < 2:
        print('usage: declared_vs_executed.py <json-report> [test-dir] [--exclude-tags a,b]')
        return 2
    report = sys.argv[1]
    root = sys.argv[2] if len(sys.argv) > 2 else 'test'
    if not os.path.isdir(root):
        print(f'::error::no test directory at {root}')
        return 1
    if not os.path.exists(report):
        print(f'::error::no json report at {report}: the suite did not run')
        return 1
    excluded = frozenset()
    if '--exclude-tags' in sys.argv:
        raw = sys.argv[sys.argv.index('--exclude-tags') + 1]
        excluded = frozenset(t.strip() for t in raw.split(',') if t.strip())
    declared = declared_names(root, excluded)
    ran, loaded, actual = executed_names(report)
    missing = [(n, f) for (n, f) in declared if n not in ran]
    for n, f in missing:
        print(f'::error::declared and never ran: {n} [{f}]')

    # A file that declares tests and produced no execution at all is the whole
    # file missing, and that is a different answer from one test missing: it is
    # the shape of a compile error in a test file, which the reporter shows as a
    # single load failure while every test inside it silently does not exist.
    by_file = {}
    for n, f in declared:
        by_file.setdefault(f, 0)
        by_file[f] += 1
    short = len(declared) - len(actual)
    # Only meaningful on a complete run. On a partial one every file that has
    # not been reached yet looks like a file that ran nothing, which is how a
    # check reports 860 failures that do not exist - the same shape as the
    # truncated names it was written to catch.
    silent = []
    if short <= 0:
        silent = sorted(f for f in by_file if by_file[f] and not any(
            n in ran for (n, g) in declared if g == f))
    for f in silent:
        print(f'::error::declares {by_file[f]} tests and ran none: [{f}]')

    if short > 0:
        print(f'::error::{short} fewer tests ran than the tree declares '
              f'({len(actual)} executed, {len(declared)} declared): a partial run')
    if excluded:
        print(f'excluded by tag {sorted(excluded)}: the files and the tests that '
              f'declare it are not counted as declared')
    print(f'{len(declared)} declared, {len(actual)} executed, {len(missing)} never ran, '
          f'{len(silent)} files ran none')
    return 1 if (missing or silent) else 0


if __name__ == '__main__':
    sys.exit(main())
