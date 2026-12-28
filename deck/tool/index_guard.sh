#!/usr/bin/env bash
# The index and the disk must agree, byte for byte, before anything is built.
#
# Why: `git add` has been seen to leave an index blob that is not the blob on
# disk, and `git status` reporting a clean tree over it. A build from that tree
# ships a file nobody wrote, and a patch cut from it is missing a file with no
# sign that it is missing. `git diff-files` does not catch it - it trusts the
# stat cache - so this compares content: every tracked path's blob hash in the
# index against the hash of the bytes on disk.
#
# Zero disagreements on one clone is not a reason to skip it: the whole point is
# that the clone that has them does not say so.
set -u

cd "$(git rev-parse --show-toplevel)" || exit 2

fail=0
n=0
while IFS= read -r -d '' rec; do
  meta=${rec%%$'\t'*}
  path=${rec#*$'\t'}
  mode=$(printf '%s' "$meta" | cut -d' ' -f1)
  sha=$(printf '%s' "$meta" | cut -d' ' -f2)
  n=$((n + 1))
  # A submodule's commit is not a file on disk.
  [ "$mode" = "160000" ] && continue
  if [ ! -e "$path" ] && [ ! -L "$path" ]; then
    echo "MISSING     $path"
    fail=$((fail + 1))
    continue
  fi
  if [ "$mode" = "120000" ]; then
    disk=$(readlink "$path" | git hash-object --stdin)
  else
    disk=$(git hash-object -- "$path" 2>/dev/null) || {
      echo "UNREADABLE  $path"
      fail=$((fail + 1))
      continue
    }
  fi
  if [ "$disk" != "$sha" ]; then
    echo "DIFFERS     $path  index $sha  disk $disk"
    fail=$((fail + 1))
  fi
done < <(git ls-files -s -z)

echo "index guard: $n tracked, $fail disagree with the disk"
if [ "$fail" -ne 0 ]; then
  echo "refusing to build: the index and the disk disagree"
  exit 1
fi
