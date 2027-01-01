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

## A drawing that has not measured itself is not a drawing

The stair plate printed 29.88 over a line drawn at 32.55, drew its soffit from
one corner to the other so the waist closed to zero at both ends, and cut two
sections of one flight with different counts. Every one of those is invisible to
the code that produced it and obvious to a measurement of what came out. The
kernel now runs the measurement as part of drawing: the perpendicular thickness
at 5, 50 and 95 per cent, every printed dimension against the distance between
the points it was drawn from, text against text, everything against the paper,
and the smallest printed word against 2 mm. `PerpendicularThickness` is kept as
a test with a negative case - a band drawn corner to corner must read as a
defect - so the check cannot pass by measuring nothing.

## One source of numbers, and the rest consume it

The slope, the steps and the section were each drawn from their own arithmetic,
so they disagreed. A plate now takes one record per flight and derives the
drawing, the printed numbers and the schedule rows from it. Two views of one
element cannot carry different counts because there is only one count.

## A field the model does not hold is a ruled line

A title block filled with a plausible project name prints, is sent, and is read
as fact. The plate prints a ruled line for every field the model did not give,
so a missing field looks missing instead of looking right.

## A returned patch names whose defect it is

"A returned" on its own reads as the sender being wrong. The report says where
the failure is - file and line - and whether it belongs to the patch or was
already in the tree, and names the owner when it is not the patch's. A patch
that comes back with no attribution sends its author looking for a mistake he
did not make, and leaves the real one unowned.

## A red count compares names, not numbers

When two trees are compared, the comparison is the set of failing test names,
not the size of the set. Nine failures against ten is not an improvement if
three names left and three different names arrived. Print the names that
appeared and the names that disappeared; if both lists are non-empty the change
is a swap until proven otherwise, and "the count went down" is not a sentence a
report may contain without its names beside it.

## The suite has a ceiling, not a list of names

`tool/suite_ceiling.txt` holds one number: how many tests the suite may fail
today. `tool/suite_ceiling.py` fails the run when the count rises, passes it
when the count holds or falls, and fails it when there is no log to read - a
cancelled run and a run that printed nothing both measured nothing, whatever
their exit code says. The names still print, as work rather than as permission.

It replaced `known_reds.txt`, which named 113 tests that were allowed to fail:
by the time it went, 85 of the failures were on it and 28 of its lines were
about tests that had gone green. A list that says "this red is fine" is a list
nobody reads, and it had become a reason for the run to fail.

## A regenerated golden is a reviewed picture, not a command

Goldens are tied to the machine and to the Flutter version that rasterised them.
A change in either flips all of them at once, and the usual answer - one
`--update-goldens` across the set - throws away every one of them in a second
without anyone looking. So: when the whole set fails together, that is not a
change in the drawing and the report says so; the pictures are regenerated one
at a time, each one looked at before it is kept, and a golden that arrives from
another box is checked against the test that compares it before it enters the
tree.

## Absence stays absence

A measurement that found nothing came back as `infinity`, and the sheet's reader
turned it into `0`, so a sheet with no views reported its smallest printed word
as 0.00 mm and was refused a second time with no name. The rule: `infinity` is
not converted to `0` to keep a `double`, and a reader of a number tells "zero"
apart from "nothing". A zero that stands where nothing was measured is the same
defect as a guard that passes by measuring nothing.

## A patch names the patches it needs

A patch built on another one's fields fails on its own with eight
`undefined_getter` errors that look like defects in the patch itself, and the
reader has no way to tell a missing prerequisite from broken code. So every
patch message names the patches it must follow, and says "independent" when it
needs none: an absent line does not mean independent, it means nobody wrote it.
The difference matters in a queue - independent lands in any order, unstated
lands nowhere.

## The head is read before the diagnosis, not after the work

An agent spent an hour diagnosing a defect on `c53a791` that was already fixed
on `65465d53b`, same number and same comment. The first command of any round is
`git log -1`, not `ls`: a diagnosis on a base nobody named is an hour that may
already have been spent. When a report says a defect is present, it says the
commit it was seen on.

## A file that leaves for the user is verified by the tool that would install it

Two builds were sent to him as ready and neither one would install. The check
that passed them was `unzip -l app.apk | grep -c META-INF`, which answered 32 -
`androidx.*.version`, `kotlinx_*.version`, `app-metadata.properties`. Library
metadata lives in the same folder as certificates, and the count was 32 on the
signed file as well, so the number could not tell the two apart. The workflow
had already printed the answer, in its own log: `this APK is unsigned: there is
no release key in this repository`. Nobody read it, and the artifact went out.

What Android reads is the signature block and the certificate inside it.
`deck/tool/apk_is_signed.sh app.apk` asks the file the same question with the
same tool: it passes the file signed by the release key, and it fails on an
unsigned file and on a file signed by a different key - the second one matters
as much as the first, because a file under another key does not install over
the app already on his phone, it asks him to remove it first and lose his
projects. A check whose answer cannot come out wrong is not a check: it is a
number that agrees with whatever you hoped for.

## A generator whose check runs by hand is a generator that is not checked

`tool/check.sh` has called both `--check` generators for a while, and nothing
in this repository runs `tool/check.sh`: no workflow names it. So the two
commands were a habit held by whoever remembered them, and both generators had
already drifted from their own output once. The rule is not "add a --check" -
that was done - it is "wire the --check into the thing that runs on every
push", and then verify the wire by making the check fail once and watching the
job go red. A gate that has never been seen failing is a gate nobody has
tested.

## A number in a picture is checked by its code point, not by the eye

A count in the plan bar said five walls and the man read zero. I read the same
screenshot, at the same size, and agreed with him: a defect report went out
saying the counter was lying, and a fix was about to be written for a bug that
did not exist. The digit was `U+0665` (٥) all along. In IBM Plex Sans Arabic
٥ is a hollow ring and ٠ is a filled dot, and at 11 px on a phone the ring is a
hair wide - the eye cannot separate them. Two facts settled it, neither of them
visual: `arCount(5)` returns `U+0665`, and the bar hides the count outright when
the sheet is empty, so `٠` beside five walls cannot be printed at all.

The rule is not "look closer". It is: a number or a letter read off an image is
a guess until the code or the string says what it is. Print the value, or read
it from the code that produces it, before it becomes a report.

## A count beside another count takes its size

The same bar holds `rows (6)` at 12 px and the wall count at 11 px muted, and
the smaller of the two is the one that got misread. Consistency is not a
decoration: two counts one above the other are read as one field, and the
smaller one reads as a footnote. A count that sits beside a bigger count takes
that count's size and weight.

And a size set in the widget is not the size on the screen. The bar had 72 px
left for two counts that wanted 101, and a `FittedBox` around them quietly
scaled both to 0.71 - a 12 px count drawn at 8.5 px. So the check is the laid
out height of the text, not the `fontSize` in the style: a count that must stay
readable wraps to a second line instead of shrinking to fit one.
