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

## An engine nothing calls is not wired

The calculation existing in `lib/` proves nothing about what the design walks
on. Four engines in this tree were computed, tested, and reached by nobody:
`computeLoads`, the seismic combinations, `combination_engine`, and the
`lateralCases` parameter of `modelColumnDesign` (called only by two tests). Each
looks finished from the inside, and each one's numbers were absent from every
design the app printed.

The check is a grep for the caller in `lib/`, not a reading of the engine:

```
rg -n 'runCombinations|lateralCases:' lib/
```

A hit in `test/` only is the finding, not the counter-evidence.

## A limit named by a table names which table

ECP 203 prints two tables in one family under one conceptual name: (6-7) is the
slenderness table, and (6-9-b) on p.6-44 is the slender circular column table.
A comment or a refusal that says "the slenderness table" and leaves the number
out has not said which one it read, and the two do not give the same ratio.

The limits in `ColumnsConfig` (`lambdaBraced`, `lambdaUnbraced`) carry no table
name today, so nothing in this tree is ambiguous yet. Whoever names one names
which table, in the same line.
