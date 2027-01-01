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

# The object store, before anything is measured on it.
#
# A pack written a minute earlier was reported "is not a GIT packfile" while the
# remote was clean: the corruption was local, and the local tree is the one that
# builds the APK. A corrupt store fails here, and the message says it is not a
# test.
if command -v git >/dev/null 2>&1 && git rev-parse --git-dir >/dev/null 2>&1; then
  _fsck=$(git fsck --full 2>&1 || true)
  if printf '%s\n' "$_fsck" | grep -qE '^(error|fatal|missing|broken)'; then
    echo "repo storage corruption, not a test failure:"
    printf '%s\n' "$_fsck" | grep -E '^(error|fatal|missing|broken)' | head -20
    exit 3
  fi
fi

# The toolchain is a variable, not a name looked up on PATH.
#
# A test that puts a fake `flutter` on PATH shadows the name for every command
# the script runs, and a guard on the gate should not be changing the
# environment it is measuring. `FLUTTER` is the one binary this script runs, so
# naming it here lets a test point at a stub without touching PATH at all.
FLUTTER="${FLUTTER:-flutter}"

WANT=3.50.3
HAVE=$("$FLUTTER" --version 2>/dev/null | head -1 | awk '{print $2}')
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
#
# The analyzer runs under a clock. A test that calls this script - and
# test/tool/check_gate_test.dart does - hangs with the whole suite behind it if
# the analyzer never returns, and a hung suite reads as a machine problem, not
# as the red it is. 300s is minutes past the slowest honest run of `lib`; past
# that the tool is not coming back and the gate says so in its own words.
run_analyze() {
  local out=/tmp/deck-analyze.txt code
  # `tool` is in the gate: a tool that does not compile still looks like a tool.
  if timeout "${DECK_ANALYZE_TIMEOUT:-300}" "$FLUTTER" analyze --no-fatal-infos --no-fatal-warnings lib tool > "$out" 2>&1; then
    code=0
  else
    code=$?
  fi
  if [ "$code" -eq 124 ]; then
    echo "analyze: the analyzer did not finish within ${DECK_ANALYZE_TIMEOUT:-300}s and was killed; this is not a pass"
    return 124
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

# Every generator in tool/ that writes a file the tree commits gets its --check
# here, and the reason is this file's own history: gen_pending_clauses and
# gen_clause_readings both drifted from what they generate, both had a --check
# that would have said so, and neither was called by anything. A generator with
# no check in the gate is a generator that drifts quietly.
python3 tool/gen_pending_clauses.py --check
python3 tool/gen_clause_readings.py --check

# The Arabic guards' baselines, both ways: a line the tree gained and a line the
# tree lost. The test in test/l10n only sees one direction - new Arabic that is
# not in the baseline - so a baseline carrying lines the tree no longer has
# stays stale forever and hides what is still there. The tool already knows how
# to check this; it was simply never called.
python3 tool/arabic_baseline.py --check

# The register against the pages it claims to have read.
#
# 6-8-3-3-3 was marked «مقروء» with three lettered items while the page carried
# a fourth on the page after, and nothing in the tree could have noticed: the
# register records what someone read, so a check over the register alone cannot
# find an item the reader never wrote down. This compares every clause that has
# a page record in docs/references/clause-items.tsv against that record, and
# prints the count of clauses still waiting for one. That count is the scope -
# a green over two covered clauses says two, not nineteen.
python3 tool/check_clause_items.py

# One core on the runner, parallel files locally: a heavy test that finishes here in
# three seconds can time out there. The suite is the same suite either way.
#
# The four numbers are printed, not just the verdict. A gate that says "green" and
# nothing else cannot be told from a gate that ran one folder: this one ran the
# whole tree, and the count is what says so. A run that printed no number did not
# measure anything, and it fails here rather than reading as a pass.
set +e
"$FLUTTER" test 2>&1 | tee /tmp/deck-test.log
code=${PIPESTATUS[0]}
set -e
line=$(tr '\r' '\n' < /tmp/deck-test.log | grep -E '^[0-9]{2}:[0-9]{2} \+[0-9]+' | tail -1)
passed=$(printf '%s' "$line" | sed -n 's/.*+\([0-9][0-9]*\).*/\1/p')
failed=$(printf '%s' "$line" | sed -n 's/.*-\([0-9][0-9]*\).*/\1/p')
skipped=$(printf '%s' "$line" | sed -n 's/.*~\([0-9][0-9]*\).*/\1/p')
passed=${passed:-0}; failed=${failed:-0}; skipped=${skipped:-0}
echo "tests: $passed passed · $failed failed · $skipped skipped · $((passed + failed + skipped)) total"
if [ -z "$line" ]; then
  echo "tests: the suite printed no count, so nothing was measured - see /tmp/deck-test.log"
  exit 4
fi
if [ "$code" -ne 0 ] || [ "$failed" -ne 0 ]; then
  exit 1
fi
echo "check: green"
