# Work rules

Rules this tree earned the hard way. Each one cost a defect; each one is
written here so the next change does not pay for it again.

## A test that fails has to be the code's fault before it is the test's

> قبل ما تعتمد تست فاشل، اتأكد إن اللي بيفشل هو الكود مش التست.

The first version of the link-length check compared a closed link's cut length
to the *section's* perimeter. A 450 x 450 column with 25 mm cover and an 8 mm
link has a correct cut length of 1760 mm, and the section's own perimeter is
1800: the check refused a bar that was right. A test that refuses a good bar is
worse than no test, because the next person bends the working code to make it
pass. The link is measured inside its cover - the perimeter it actually goes
round - and the planted 28 mm row is the violation the check is seen to catch.

## A number has a lower limit, not an upper one

"Reasonable for the element's size" is not a check. A cut length shorter than
the bar's own closed perimeter cannot be bent, and that is physical. An upper
limit is a guess about a drawing nobody has read yet.

## The schedule is the reference

Drawings walk to the schedule's marks, never the other way round. A calculation
inside a drawing function dies with the drawing; that is how the concrete
quantity and the L1/L2/L3 marks drifted from the schedule they were meant to
show.

## Numbers come from runs

Every number in a report is printed by `dart run` in this tree, or read out of
the text layer of a rendered PDF. Not estimated, not carried over from an
earlier tree.

## Nothing is called "tested" that CI has not run

There is no Flutter SDK where the patches are cut. A test written here is a
declaration: it parses, and its types resolve against the real signatures, and
that is all that has been shown. Say "written, verification is on CI".

## A number a function computes for someone else leaves it as data

> الرقم اللي بيطلع من دالة بتستخدمه في مكان تاني لازم يطلع منها كبيانات، مش يتحسب جواها.

Three in one day, all the same cause: the concrete quantity was computed inside
the drawing function, so the board could not read it and the two drifted; the
beam's span geometry is computed inside `beamElementSchedules`, so no view can
draw a beam; the stair takeoff lived in the report, so the schedule and the
drawing each had their own idea of how much steel there was. A number that only
exists inside the function that needed it first is a number nobody can check.

And the same family, found the same day: the render script wrote the sheet
number into the title block by hand (`block('S-10', ...)`) while the set printed
the register's number beside it. A number typed next to a number computed is
two numbers, and the one on the paper is the one nobody checked. If a tool
renders a sheet, it takes the number from the register like the sheet does.

## A measurement proves the design ran before it measures anything

> أي تست بيقيس كمية لازم يتأكد الأول إن التصميم عدّى، والتست يقول اسم اللي ناقص.

Four tests measured a wall's bar diameters and its steel in kilos. Every one of
them was red, and none of them failed on a bar: the wall was refused at the
fixture - `The walls are not computed: dc is not entered` - so the schedule was
empty and the assertions about 8 mm, 10 mm and 125.6 kg never ran. The names on
those tests described what they were looking for, not what happened, and a
fixture with one more input would have turned them green without anyone
noticing they were not measuring anything.

So a test that measures a quantity asserts the design passed first, and the
guard carries the refusal:

```dart
expect(
  refusals,
  isEmpty,
  reason: 'the wall was refused: ${refusals.join(' · ')}',
);
```

or, where the function returns rows rather than a refusal list,

```dart
expect(rows, isNotEmpty, reason: refusals.join('\n'));
```

A bare `expect(refusals, isEmpty)` is a guard that hides its own reason: the
report reads "Expected: empty / Actual: [...]" in a test called *the horizontal
bars go from 8 mm to 10 mm*, and the reader looks at the bars.

The sweep at the time this was written: ten files pass a `refusals:` list. Four
guarded it with the refusal in the reason already (`slab_ribbed_model_test`,
`bar_rows_per_element_test`, `plate_marks_test`, `slab_shrinkage_test`), three
carried a bare guard (`walls_steel_kg_test`, `walls_page_verdicts_test`,
`walls_path_test`), and the rest either refuse nothing in their fixture or
measure nothing.

## A screen that prints a moving time cannot be photographed

> أي شاشة بتعرض وقت متغير مش قابلة للاختبار، والوقت بياخده من مصدر واحد.

The census changed sixty of sixty-one images on every run. The screens had
not changed: the save banner printed when the save landed, and the store
stamped it with `DateTime.now()`, so every baseline carried the wall clock
and the diff said "everything moved" about a run where nothing had.

The store reads one clock, `saveClock`, and a test fixes it. The rule is
wider than the census: any screen that prints a time, a date or an "in three
minutes" takes it from a source a test can set, and no widget calls
`DateTime.now()` to print one. A relative time is the same defect in
disguise - it moves without a write.

The other half of the same lesson, found in the same run: a picture taken
while the screen is still loading is a picture of the loading state. The
census waits until no progress indicator is on the screen, bounded, and then
fails if one still is.

## The page is drawn in the direction the app runs in

The app wraps its tree in a Directionality from `isAr`; the census built its
own MaterialApp, took its direction from a locale it never set, and drew
sixty-one Arabic screens left-to-right. The words were right and the order
was not, and every census image was a picture of an app nobody runs. The
census now wraps the shell the same way and asserts
`Directionality.of(AppShell)` is `rtl`, so the harness cannot drift back.

The correction also exposed what a wrong direction hides: the value line
under each check, «83.04 kNm / 120.556 kNm», printed as «kNm / 120.556 kNm
83.04» - value and limit swapped, which reads as a failed check. A Latin
pair inside an Arabic row is isolated LTR, or the numbers tell a different
story from the one the row means.

## Evidence carries the run it came from

> أي صورة أو ملف بيتستخدم كدليل لازم يحمل بصمته: الوقت والهيد والحجم.

Three tools lied in one evening, and all three the same way: they said
"this is the evidence" and the evidence was not from this run.

- the census drew every Arabic screen left-to-right, because it built its own
  MaterialApp and never set a direction;
- the census photographed screens that were still loading, so a spinner stood
  where the screen should be;
- `test/failures/` is never emptied, so an hour-old master/test pair read as
  the failure of the run in front of the reader - and a whole conclusion was
  built on a picture of a different tree;
- the census drew its sixty-one images on a project with no wall in it, so the
  wall page printed «the model holds no wall yet» in every one of them. The
  census covered a page nobody runs, and the screens the wall reaches - the
  wall page, the plan, the 3D, the checks, the bill, the plates - had no
  picture at all. A fixture without the member a screen is about is a fixture
  of a project the app cannot reach.

The rule: an image or a file used as evidence names its own run - the time, the
commit, the size - and is rejected when it is not from this one. The cheap half
of it: empty `test/failures/` before every run, so a stale pair cannot be
mistaken for a fresh one. The project the picture was drawn on is part of the
run too: the census draws the building and the same building with one wall in
it, in one pass, so the screen that needs the wall has a picture of itself and
the difference between the two is the wall. A verification tool checks itself
before it checks anything else.

## A rejected patch leaves files behind, and `git add -A` takes them

> الباتش المرفوض بيشيل ملفاته الجديدة كمان، مش المتتبعة بس.

Twice in one night a rejected patch got half-committed, both times by the same
command. `git checkout --` restores the files a patch modified; it does nothing
for the files a patch **created**, so those stay in the tree, untracked, looking
like work in progress. `git add -A` then takes them, and the next commit carries
a piece of a patch that was refused - a `__pycache__` binary once, a retired
table list the second time, which then blocked the replacement patch from
applying at all.

The rule: when a patch is refused, remove its new files as well as restoring its
edited ones, and read `git status` for `A` and `??` entries before any commit
that uses `-A`. A rejected patch must leave nothing behind, or the next person
inherits half of it and cannot tell which half.
