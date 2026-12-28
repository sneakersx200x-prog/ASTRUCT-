#!/bin/sh
# One bundle, named for the commit it carries.
#
# Two bundles went out carrying an older head than the message said, because the
# `cd` and the `git bundle` were one line: the first failed, the second ran
# somewhere else, and the file left behind was yesterday's. `set -e` stops the
# line at the first failure, and the head is in the file's name, so a mismatch is
# visible before anything is sent.
#
# The range is the base the merger already has, not `--all`: a bundle of every
# ref in this clone is 32 MB and cannot be attached to anything.
#
#   deck/tool/ship.sh [base]      base defaults to 6c01533
set -e
cd "$(git rev-parse --show-toplevel)"
BASE="${1:-6c01533}"
H=$(git rev-parse --short HEAD)
B="/tmp/ship-$H.bundle"
git bundle create "$B" "$BASE..HEAD" >/dev/null
git bundle verify "$B" >/dev/null
# The copy that gets attached is made here, from the file that was just verified,
# and named by the same variable: a bundle assembled by hand is how a stale one
# left this box twice.
cp "$B" /downloads/
ls -la "$B" "/downloads/$(basename "$B")"
echo "HEAD=$H"
echo "BASE=$BASE"
