# Seven numbers that read zero when nobody entered them

The rule this file works to, decided on 28 December: **a zero can be a judgment
or an absence, and the difference is not in the number - it is whether somebody
said it.** `dropMm` with no drop stated is a judgment ("there is no drop"); a wall
with no load stated is an absence ("nobody has said what this wall carries").
The first stays a zero and is said in words, which the engine already does. The
second is a null.

The working form: **a null is an absence, a zero is a judgment.** `supportMm ?? 0` says "this stair is supported on nothing"
when what is true is "nobody said how deep the support is". The first is a
design. The second is the absence of one, and it prints with the same certainty.

The pattern is the one `wind_engine.dart` uses and `WIND_ROOF_SLOPE_NOT_SET`
names: the row reads **incomplete**, carries the field that is missing, and
nothing downstream is computed on a number that was never entered. It is one
pattern for the whole app, not a decision per site.

## The seven that are left, and what each number feeds

Line numbers are on `deck-main` at `30c6355`; they move, so grep the field.

| site | the field | what the zero becomes today |
| --- | --- | --- |
| `stair_detailing.dart:540` | `base.cantileverSupportMm ?? 0.0` → `available` | the minimum the drawing's anchorage is measured against |
| `stair_detailing.dart:752` | `supportMm: supportMm ?? 0` | the bearing depth on `StairDetail` |
| `stair_detailing.dart:916` | `stirrupSpacingMm: r.sSupport ?? 0` | a tie spacing of 0 mm on a construction detail |
| `stair_detailing.dart:2211` | `availableIntoSupport ?? 0` | the length available inside the support |
| `stair_engine.dart:231` | `toothNoseMm ?? 0` | t1 of the saw-tooth section |
| `stair_engine.dart:232` | `toothRiserMm ?? 0` | t2 of the saw-tooth section |
| `stair_space.dart:273` | `stairWidthMm ?? 0` from JSON | the solver then uses the code minimum 1100 (1300 above four units) and the sheet prints it as the project's width |

`stair_engine.dart:237` (`(toothNoseMm ?? 0) > 0`) is **not** a defect: it asks
"was it entered?", so the zero there is a meaning and not a value.

`stair_detailing.dart:1422` (`base.dropMm ?? 0`) is **not** a defect either, and
was taken off this list on 28 December: the test on this tree is called "the
drop: no drop is said in words, and a short one names its fix", so a stair with
no drop draws flat because the engine says so in words. Somebody said it.

## Why these seven are one batch and not seven commits

Each of the `StairDetail` ones is a field typed `double`, and the consumers are
not all in the engine:

- `supportMm` → `stair_drawings.dart`
- `availableMm` → `schedule_engine.dart`, `ld_rule.dart`
- `stirrupSpacingMm` → `schedule_engine.dart`, `bar_schedules.dart`, `dxf/`
- `dropMm` → `stair_engine.dart`
- `designThicknessMm` → the detailer, the drawings and the sheet

So a null in the engine reaches the painter, the screen and the PDF in the same
change. Changing one field to `double?` on its own leaves the tree uncompilable
and the drawing half-labelled, which is how two of the three get forgotten. The
batch is: type the fields `double?`, make each consumer print "not stated"
beside the line instead of drawing at zero, and one test per field that a stair
with that field missing returns `incomplete` naming it.

`stair_space.dart:273` is the other kind and takes a different shape: the width
the solver worked on and the width the engineer entered are two numbers when the
solver used the code minimum, so they are two fields. One field showing 900 while
the arithmetic used 1100 is a page that hides the difference; the reader who
shows the difference is the reference.

## The test each one needs

Not "the row is incomplete" alone - that passes if the row is incomplete for
the wrong reason. The test asserts the row names the field, and that the number
beside it is absent rather than zero:

    expect(detail.refused || row.state == incomplete, isTrue);
    expect(row.detail, contains('the support depth'));
    expect(row.value, isNull);   // not 0

## What not to do

- Do not delete the line from the drawing. A line that is not there says "there
  is nothing here"; a line marked "not stated" says "this is here and its size is
  unknown". The second is true and the first is a lie. «ضعيف متمسحش».
- Do not label the number and keep computing on the zero. A number computed on
  zero with a warning beside it is still a number computed on zero.
