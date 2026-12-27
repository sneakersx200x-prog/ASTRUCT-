#!/usr/bin/env bash
# What CI runs, in one command.
#
# Every agent used to spend part of an evening proving its own innocence against a
# difference nobody had named: a test green on one box and red on the runner. Two
# causes, both fixed here - the SDK version, and the command list living in a
# workflow file nobody ran locally.
#
# CI pins Flutter 3.50.3 (see .github/workflows/analyze.yml and deck-apk.yml). If
# your `flutter --version` says something else, this script says so and stops
# before it gives you a signal you cannot use.
#
#   deck/tool/check.sh          analyze, then the whole suite
#   deck/tool/check.sh fast     the suite only
set -euo pipefail
cd "$(dirname "$0")/.."

WANT=3.50.3
HAVE=$(flutter --version 2>/dev/null | head -1 | awk '{print $2}')
if [ "$HAVE" != "$WANT" ]; then
  echo "flutter is $HAVE here and CI runs $WANT."
  echo "A green here would not be a green there. Install $WANT, or say in your report"
  echo "which version you ran on - a green without a version is not evidence."
  exit 2
fi

flutter pub get

if [ "${1:-all}" != "fast" ]; then
  # The analyzer's own exit code is the gate, not the text it prints.
  #
  # `--no-fatal-warnings` and `--no-fatal-infos` mean a non-zero exit is either
  # a real error or the analyzer failing to run at all, and both have to stop
  # the check. Counting `error •` lines was the gate before, and it read a
  # crashed analyzer as a clean one: a tool that never ran prints no error line,
  # so E came out 0 and the check said green on the crash. Warnings and infos
  # are still printed and counted, so the debt stays visible.
  if ! flutter analyze --no-fatal-infos --no-fatal-warnings lib > /tmp/deck-analyze.txt 2>&1; then
    E=$(grep -c 'error •' /tmp/deck-analyze.txt || true)
    grep 'error •' /tmp/deck-analyze.txt | head -20 || true
    echo "analyze: $E errors (or the analyzer did not run - see /tmp/deck-analyze.txt)"
    exit 1
  fi
  E=$(grep -c 'error •' /tmp/deck-analyze.txt || true)
  W=$(grep -c 'warning •' /tmp/deck-analyze.txt || true)
  I=$(grep -c 'info •' /tmp/deck-analyze.txt || true)
  echo "errors=$E warnings=$W infos=$I"
  # Both gates, because they fail for different reasons: the exit code above
  # catches an analyzer that crashed or an error the tool calls fatal, and this
  # count catches an error printed while the tool still exited 0.
  if [ "$E" -ne 0 ]; then
    grep 'error •' /tmp/deck-analyze.txt | head -20 || true
    echo "analyze: $E errors"
    exit 1
  fi
fi

# The Arabic guards' baselines, both ways: a line the tree gained and a line the
# tree lost. The test in test/l10n only sees one direction - new Arabic that is
# not in the baseline - so a baseline carrying lines the tree no longer has
# stays stale forever and hides what is still there. The tool already knows how
# to check this; it was simply never called.
python3 tool/arabic_baseline.py --check

# One core on the runner, parallel files locally: a heavy test that finishes here in
# three seconds can time out there. The suite is the same suite either way.
flutter test
echo "check: green"
