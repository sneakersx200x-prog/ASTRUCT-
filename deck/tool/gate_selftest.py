#!/usr/bin/env python3
"""The gate, handed a red it was built to catch.

A gate that has never been seen to fail is a gate nobody has measured. Every
check in this repository that went quiet had the same shape: it existed, it was
called by nothing, and the branch looked fine. So each text guard in the fast
gate gets a deliberate red here, in a copy of a tree it is pointed at, and the
run fails if the guard stays green.

The fixtures are small on purpose: the guard is asked to catch one known
violation, not to reproduce the real tree. The real tree is measured by the
guards themselves, one step above this one.

    python3 tool/gate_selftest.py
"""
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
GUARDS = ('arabic_baseline.py', 'shot_clock_guard.py')


def fixture(tmp, name):
    root = os.path.join(tmp, name)
    os.makedirs(os.path.join(root, 'tool'))
    for g in GUARDS:
        shutil.copy(os.path.join(HERE, g), os.path.join(root, 'tool', g))
    return root


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)


def run(root, guard, *args):
    p = subprocess.run(
        [sys.executable, os.path.join(root, 'tool', guard), *args],
        capture_output=True, text=True,
    )
    return p.returncode, (p.stdout + p.stderr).strip()


CAUGHT = []


def expect(label, root, guard, want, args=()):
    code, out = run(root, guard, *args)
    ok = (code == 0) if want == 'green' else (code != 0)
    CAUGHT.append(ok)
    print('%-58s %s (exit %d)' % (label, 'as expected' if ok else 'WRONG', code))
    if not ok:
        print(out[-2000:])
    return ok


def main():
    ok = True
    with tempfile.TemporaryDirectory() as tmp:
        # The Arabic guard: a clean engine file passes, one Arabic sentence
        # added to it does not.
        root = fixture(tmp, 'arabic')
        write(os.path.join(root, 'lib/engine/sample.dart'), "final int x = 1;\n")
        write(os.path.join(root, 'test/l10n/engine_arabic_baseline.txt'), '')
        ok &= expect('arabic guard, a clean engine file', root, 'arabic_baseline.py', 'green', ('--check',))
        write(os.path.join(root, 'lib/engine/sample.dart'),
              "final int x = 1;\nfinal String s = 'مم';\n")
        ok &= expect('arabic guard, one Arabic sentence added', root, 'arabic_baseline.py', 'red', ('--check',))

        # The shot clock guard: a picture test through the shell without the
        # clock fails, and the same file with the clock passes.
        root = fixture(tmp, 'clock')
        test = os.path.join(root, 'test/screens/shot_test.dart')
        write(test, "void main() {\n  testWidgets('a page', (WidgetTester t) async {\n"
                    "    await t.pumpWidget(const AppShell());\n"
                    "    await expectLater(find.byType(AppShell), matchesGoldenFile('g/a.png'));\n"
                    "  });\n}\n")
        ok &= expect('shot clock guard, a picture without saveClock', root, 'shot_clock_guard.py', 'red')
        write(test, "void main() {\n  setUp(() => saveClock = () => DateTime(2026, 1, 1));\n"
                    "  testWidgets('a page', (WidgetTester t) async {\n"
                    "    await t.pumpWidget(const AppShell());\n"
                    "    await expectLater(find.byType(AppShell), matchesGoldenFile('g/a.png'));\n"
                    "  });\n}\n")
        ok &= expect('shot clock guard, the same picture with saveClock', root, 'shot_clock_guard.py', 'green')

    # The number, because a self-test that prints only a verdict cannot be told
    # from one that ran no fixtures at all.
    print('gate selftest: %d of %d reds caught, %s'
          % (sum(1 for c in CAUGHT if c), len(CAUGHT),
             'every guard caught the red it was given' if ok
             else 'A GUARD DID NOT CATCH ITS RED'))
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
