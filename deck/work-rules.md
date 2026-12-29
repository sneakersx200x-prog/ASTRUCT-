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
