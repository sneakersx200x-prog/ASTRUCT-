#!/usr/bin/env python3
"""Shared state, reset by the file that touches it.

A test that is green in the suite and red on its own is a test leaning on
another one's state, and it is the shape that bit us on 24 Dec: a singleton
left set by one test made the next one pass for the wrong reason, and the file
alone said nothing worked.

Four objects in this app outlive a widget: the footing project, the pile-cap
project, the store's debounce timer, and the opening's played flag. A test file
that reads or writes one of them has to reset it, or the next file inherits it.

The language is a fifth, and it is reset once for the whole suite rather than
per file: test/flutter_test_config.dart runs before every test in every file.
A file that names the switch is held to that harness still resetting it, which
is the check that would have caught three hundred tests going red in silence.

This checks the test files, not the app: for every file that holds a test and
names one of those objects, the reset has to be there and its own import has to
be in the file - an inserted `dispose()` with no import does not compile, and a
reset nobody calls is a comment.

Usage, from apps/mobile_app:
  python3 tool/test_state.py
"""

import os
import re
import sys

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEST = os.path.join(APP, 'test')

# symbol: (the reset that must be in the file, the file that declares it)
SHARED = {
    'FootingsProject': ('FootingsProject.resetShared', 'footings_project.dart'),
    'PileCapProject': ('PileCapProject.resetShared', 'pile_cap_project.dart'),
    'CombinedFootingProject': ('CombinedFootingProject.resetShared',
                               'combined_footing_project.dart'),
    'StairsProject': ('StairsProject.resetShared', 'stairs_project.dart'),
    'StartIntro': ('StartIntro.playedThisRun = false', 'design/start_screen.dart'),
    'AppState.instance.store': ('store.dispose()', 'app_state.dart'),
}

# Shared state the harness resets for every test, so no file has to do it
# itself. A symbol named by any test file is held to the harness still
# resetting it: the language was left unreset and three hundred tests read
# Arabic words with English finders, each failing with no message at all.
HARNESS = 'flutter_test_config.dart'
HARNESS_RESETS = {
    'setLanguage(': ("setLanguage('en')", 'the language every test starts in'),
}

TESTS = re.compile(r'\b(?:test|testWidgets)\(')


def main():
    if not os.path.isdir(TEST):
        print('test_state: run me from apps/mobile_app')
        return 2
    failures = []
    checked = 0
    harness_used = set()
    for name in sorted(os.listdir(TEST)):
        if not name.endswith('.dart'):
            continue
        text = open(os.path.join(TEST, name), encoding='utf-8',
                    errors='replace').read()
        for symbol in HARNESS_RESETS:
            if symbol in text:
                harness_used.add(symbol)
        if not TESTS.search(text):
            continue  # a helper, not a test file: the file that holds the test
            # resets it
        checked += 1
        for symbol, (reset, defining) in SHARED.items():
            if symbol not in text:
                continue
            if reset not in text:
                failures.append(
                    'test/%s holds a test and uses %s without %s: whatever it '
                    'leaves set, the next file inherits' % (name, symbol, reset))
            if defining not in text:
                failures.append(
                    'test/%s uses %s and does not import %s'
                    % (name, symbol, defining))
    harness_path = os.path.join(TEST, HARNESS)
    harness = ''
    if os.path.exists(harness_path):
        harness = open(harness_path, encoding='utf-8',
                       errors='replace').read()
    for symbol in sorted(harness_used):
        reset, why = HARNESS_RESETS[symbol]
        if reset not in harness:
            failures.append(
                '%s is named by a test file and test/%s does not contain %s, '
                'which is %s' % (symbol.rstrip('('), HARNESS, reset, why))

    if failures:
        print('test_state: FAILED (%d)' % len(failures))
        for f in failures:
            print('  !! ' + f)
        return 1
    print('test_state: %d test files, every shared object they touch is reset'
          % checked)
    return 0


if __name__ == '__main__':
    sys.exit(main())
