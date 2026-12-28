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
#   deck/tool/check.sh analyze  the analyzer alone, which is what the gate test
#                               drives with a stub toolchain
set -euo pipefail
cd "$(dirname "$0")/.."

# The toolchain is a variable, not a name looked up on PATH.
#
# A test that puts a fake `flutter` on PATH shadows the name for every command
# the script runs, and a guard on the gate should not be changing the
# environment it is measuring. `FLUTTER` is the one binary this script runs, so
# naming it here lets a test point at a stub without touching PATH at all.
FLUTTER="${FLUTTER:-flutter}"

# A tool that is not there is not a version mismatch, and it is certainly not a
# pass. This script used to fall through to the version comparison, which read
# the missing binary as "flutter is  here" and exited 2 - a number that says
# something else. Worse is the shape the APK step had: report that the work was
# skipped and succeed anyway. A green from a check that ran nothing is worse
# than a red, because a red is looked for.
if ! command -v "$FLUTTER" >/dev/null 2>&1; then
  echo "check: '$FLUTTER' is not on PATH here."
  echo "Nothing ran: not the analyzer, not the dictionary guard, not the suite."
  echo "This is not a pass. Install the toolchain, or read the report that says"
  echo "which commands did not run - do not read the exit code as a green."
  exit 3
fi

WANT=3.50.3
HAVE=$("$FLUTTER" --version 2>/dev/null | head -1 | awk '{print $2}')
if [ -z "$HAVE" ]; then
  echo "check: '$FLUTTER' is on PATH but printed no version - it did not run."
  echo "Nothing below this line ran, and this is not a pass."
  exit 3
fi
if [ "$HAVE" != "$WANT" ]; then
  echo "flutter is $HAVE here and CI runs $WANT."
  echo "A green here would not be a green there. Install $WANT, or say in your report"
  echo "which version you ran on - a green without a version is not evidence."
  exit 2
fi

"$FLUTTER" pub get

# The analyzer, as one step that can be run on its own.
#
# The exit code is the gate, and it says three different things:
#
#   0    the analyzer ran and found nothing. Clean.
#   1    the analyzer ran and found something. `--no-fatal-warnings` and
#        `--no-fatal-infos` are on, so that something is an error.
#   else the analyzer did not run - a crash, a missing toolchain, 127 from a
#        shell that could not find it.
#
# Counting `error •` lines was the gate before this, and it read the third case
# as the first: a tool that never ran prints no error line, so the count came
# out 0 and the check went green on the crash. The counts are still printed and
# still fail the check, because a tool can print an error and still exit 0, but
# they are no longer the only thing that decides.
run_analyze() {
  local out=/tmp/deck-analyze.txt code
  if "$FLUTTER" analyze --no-fatal-infos --no-fatal-warnings lib > "$out" 2>&1; then
    code=0
  else
    code=$?
  fi
  local E W I
  E=$(grep -c 'error •' "$out" || true)
  W=$(grep -c 'warning •' "$out" || true)
  I=$(grep -c 'info •' "$out" || true)
  echo "errors=$E warnings=$W infos=$I"
  if [ "$code" -eq 0 ]; then
    if [ "$E" -ne 0 ]; then
      grep 'error •' "$out" | head -20 || true
      echo "analyze: $E errors, and the analyzer exited 0"
      return 1
    fi
    return 0
  fi
  if [ "$code" -eq 1 ]; then
    grep 'error •' "$out" | head -20 || true
    echo "analyze: $E errors"
    return 1
  fi
  echo "analyze: the analyzer did not run (exit $code) - see $out"
  head -5 "$out" || true
  return 1
}

case "${1:-all}" in
  analyze) run_analyze; exit $? ;;
  fast) ;;
  *) run_analyze ;;
esac

# The dictionary is one shared file, and a duplicate key in a const map is a
# compile error for the whole app, not a warning about one line. The analyzer
# catches it only when l10n.dart is in the set it is asked about, and a run that
# analyzes the files somebody touched never asks - so it is asked here by name.
# The counter runs beside it because a const map drops the second copy silently:
# the map still builds, the entry just disappears, and nothing says so.
"$FLUTTER" analyze lib/l10n/l10n.dart
python3 tool/l10n_duplicate_keys.py

# `ts` is the style helper. A local called `ts` - the shape that did it twice
# is `final double? ts`, a slab thickness - turns every `ts(context, ...)`
# below it into a call on a number, and the compiler names the call site
# rather than the shadow, which sends the reader to the wrong fix.
python3 tool/no_shadowed_ts.py

# The Arabic guards' baselines, both ways: a line the tree gained and a line the
# tree lost. The test in test/l10n only sees one direction - new Arabic that is
# not in the baseline - so a baseline carrying lines the tree no longer has
# stays stale forever and hides what is still there. The tool already knows how
# to check this; it was simply never called.
python3 tool/arabic_baseline.py --check

# One core on the runner, parallel files locally: a heavy test that finishes here in
# three seconds can time out there. The suite is the same suite either way.
"$FLUTTER" test
echo "check: green"
