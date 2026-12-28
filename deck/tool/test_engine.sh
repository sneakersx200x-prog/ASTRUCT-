#!/usr/bin/env bash
# The engine suite, in halves.
#
# Run whole, the engine suite dies in flutter_tools itself at about two minutes
# with "Bad state: Cannot close sink while adding stream" - a crash in the tool,
# not a failed test, and it takes the count with it. A run that ends like that
# proves nothing: a red test sitting after the crash is never reached and never
# reported, so "the tool crashed" reads as "the suite is fine".
#
# So it runs as two batches and reports both counts. A failure in either batch
# stops the script with that batch's name on it.
#
#   deck/tool/test_engine.sh
set -euo pipefail
cd "$(dirname "$0")/.."

mapfile -t files < <(ls test/engine/*_test.dart | sort)
half=$(( (${#files[@]} + 1) / 2 ))
first=("${files[@]:0:$half}")
second=("${files[@]:$half}")

echo "engine suite, batch 1 of 2: ${#first[@]} files"
flutter test "${first[@]}"
echo "engine suite, batch 2 of 2: ${#second[@]} files"
flutter test "${second[@]}"
echo
echo "engine suite: both batches green."
echo "A crash in this log is not a result: if the run dies before this line,"
echo "whatever ran after the crash was never reported - rerun it, do not read"
echo "the silence as green."
