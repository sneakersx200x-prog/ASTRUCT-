# Work rules

Things that cost somebody a night, written down so the next person does not pay
for them again. One line per rule, with what it cost.

## The clone takes the wrong branch

`git clone` of this repository checks out **`e6a78a31`** - the android/CI line -
because that is the remote's default branch. **The product is on `deck-main`.**

A clone that stops at the default branch does not have `7b5edd42` in its history,
so `git bundle` fails with `error: <sha>` and a bundle made from it is missing the
base everybody else has. That is what made a bundle look like it came from a
repository with a missing object; the repository was clean - `git fsck --full`
returns nothing, 62915 objects in one pack.

Before you build or verify a bundle:

```
git fetch origin deck-main
git checkout deck-main
```

## A checkout carries uncommitted files into the next branch

`git checkout <other-branch>` keeps modified files in the working tree. A patch
applied on a scratch branch and rejected there is still sitting there, and
`git add -A` on the next branch commits it. That is how a rejected 731-line
patch reached CI inside a commit about a caption.

Before leaving a scratch branch:

```
git checkout -- .
git clean -fd
```

## `git apply --check` is not a gate

It checks the context, not the integration. Three times tonight a patch passed
`git apply --check` with exit 0 and then failed to compile or failed its own
tests. The gate is, on a clean worktree:

```
flutter analyze --no-fatal-infos --no-fatal-warnings lib test
```

`lib` alone is not enough: an undefined symbol in a test is invisible to
`flutter analyze lib`, and it only surfaces when `flutter test` fails to load the
file. That is how a bundle with an undefined name passed an "analyze clean" gate.

## A green that cannot fail is not a measurement

`'$connected / $connected'` is a fraction that can only ever read one. A guard
that passes whether it finds one Arabic line or a thousand measures nothing. When
a test goes green, ask what it would take to make it red, and check that it does.

## A test that cannot be built is not a test

A golden that renders every glyph as a box (tofu) proves nothing about the screen
it claims to hold, and a reader who accepts it is accepting a picture of nothing.
Look at the image before you commit it.

## A number from a log that was cut is not a number

A truncated test list said 47 of 168; the guard said 123. Count from the run, or
say it is unverified.

## A branch's own tests are not the gate

A branch that passes its own files can still break the tree. `deck/frame-joint`
was 35/35 on its frame tests and turned `floor_bands_test` red the moment it
landed. The gate is `flutter test test/engine` in full plus the folders the
branch touches - never the branch's files alone.

## An engine imported only by its tests is an engine that is not there

Three in one day: the areal load chain (`computeLoads` with no caller), the
seismic combinations, and `combination_engine.dart` with zero imports across
`lib`. Each was written, tested and printed in a report as done, and each
described nothing: every building designed on the reference loads, every design
load 12.853. A green test on an engine nothing calls is a green test on a
library, not on the app. Before calling an engine wired, name the caller.

## The message is a headline, not a diagnosis

Three times in one night the failing assertion named one thing and the cause was
another: `StateError` in `scrollUntilVisible` from a page that threw while
building, a red in `floor_bands` from a merge three commits back, and `?? 0` in
`beam_loads` blamed for tests that were already red. Read the first exception in
the log, not the last line of the summary.
