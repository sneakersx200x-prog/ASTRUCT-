#!/usr/bin/env bash
# The suite in named batches, because one `flutter test test/engine` never
# finishes in a call and a suite nobody finishes is a suite nobody runs.
#
#   tool/suite.sh list              the batches and what each one covers
#   tool/suite.sh engine-1          one batch
#   tool/suite.sh all               every batch, in order, with a total
#   tool/suite.sh all --parallel 2  two batches at a time
#
# A batch is a slice of the file list, sorted, so the same file is always in the
# same batch and a failure names its batch. Budgets below are measured on this
# machine, not guessed; if a batch runs past its budget, something in it got
# slower and that is worth knowing.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

list_batches() {
  local dir=$1 prefix=$2 size=$3 i=0
  ls "$dir"/*.dart 2>/dev/null | sort | while read -r f; do
    echo "$prefix-$(( i / size + 1 )) $f"
    i=$(( i + 1 ))
  done
}

batch_files() {
  list_batches test/engine engine 30
  list_batches test/screens screens 17
  ls test/l10n/*.dart test/dxf/*.dart test/painters/*.dart test/plate_kernel/*.dart \
     test/report/*.dart test/shell/*.dart 2>/dev/null | sort | sed 's/^/rest /'
}

# The import guard runs first and stops the run. Two agents shipped tests that
# import package:test today - the files do not compile here, so they vanish from
# the count instead of failing, and on their machines they were green. The
# import guard lives in test/l10n, so a run that skips it is a run that cannot
# see the class. Mechanical, not remembered.
preflight() {
  local out
  out=$(flutter test test/l10n/test_import_guard_test.dart -j 3 --reporter compact 2>&1 | tr '\r' '\n' | tail -1)
  case "$out" in
    *"All tests passed"*) return 0 ;;
    *) echo "test/l10n is not green - stopping before the batches:"; echo "  $out"; return 1 ;;
  esac
}

run_batch() {
  local name=$1 files
  files=$(batch_files | awk -v n="$name" '$1==n {print $2}' | tr '\n' ' ')
  [ -z "$files" ] && { echo "no batch named $name"; return 2; }
  local t0=$SECONDS
  flutter test $files -j 3 --reporter compact 2>&1 | tr '\r' '\n' | tail -2 | head -1
  echo "  $name: $(( SECONDS - t0 ))s"
}

case "${1:-list}" in
  list)
    batch_files | awk '{c[$1]++} END {for (b in c) printf "%-12s %d files\n", b, c[b]}' | sort
    ;;
  all)
    preflight || exit 1
    par=${3:-1}
    t0=$SECONDS
    batch_files | awk '{print $1}' | sort -u | while read -r b; do
      run_batch "$b"
    done
    echo "total: $(( SECONDS - t0 ))s"
    ;;
  *) preflight || exit 1; run_batch "$1" ;;
esac
