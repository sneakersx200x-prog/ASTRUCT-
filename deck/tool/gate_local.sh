#!/usr/bin/env bash
# The five checks the CI gate runs that the local test run does not.
#
# Every "clean" report that turned out to be red on CI had the same shape: the
# local tests passed and one of these was never run. They are fast, and they are
# the ones that fail on a change that is real and in the wrong place - an Arabic
# line added to an engine file, a page drawn without the app's direction, a test
# writing to a folder that exists on one machine.
#
#     tool/gate_local.sh
#
# Prints one line per check and a verdict. A check that cannot run says so; it
# never passes by default.
set -uo pipefail
cd "$(dirname "$0")/.."
FLUTTER=${FLUTTER:-flutter}
fails=0
run() {
  local name="$1"; shift
  if "$@" >/tmp/gate_local.out 2>&1; then
    echo "  ok    $name"
  else
    echo "  FAIL  $name"
    tail -12 /tmp/gate_local.out | sed 's/^/        /'
    fails=$((fails + 1))
  fi
}

echo "gate, locally:"
run "gate_selftest"        python3 tool/gate_selftest.py
run "reference_audit"      python3 tool/reference_audit.py
run "engine language"      "$FLUTTER" test test/l10n/engine_language_guard_test.dart
run "page direction"       "$FLUTTER" test test/screens/host_direction_guard_test.dart
run "no downloads path"    "$FLUTTER" test test/tool/no_downloads_path_test.dart

echo
if [ "$fails" -eq 0 ]; then
  echo "5 checks passed. This is the gate's fast set, not the suite: 945 test files are not measured here."
  exit 0
fi
echo "$fails of 5 checks failed. Nothing here is green."
exit 1
