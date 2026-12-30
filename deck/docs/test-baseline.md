# Test baseline

The numbers a run is measured against, taken on the head named beside them and
before any edit. A count from another tree is not a baseline.

## A fixture that expects columns must state the bracing

Any fixture whose page designs columns states **both**, in the project's
`model` module:

- `columnBraceX` / `columnBraceY` (`1` = braced), and
- `braceConditions: true`.

A fixture that states one without the other resolves to "not stated". The brace
state stays unknown, the column design produces no rows, and the page designs
nothing: every footing is skipped with *"the column has no design rows: its
design was refused or never ran"*, the pad count is zero, and the sheet draws
one box that names the absence and not the cause - *no pad is drawn on this
plan; the design produced not one footing and did not say why*. The cause is
in `footing_engine.dart`, where that sentence is printed instead of the column
design's own refusal. The grades go with it - `slab/fcu` and `slab/fy`, or the
matching `ProjectInputs` fields - or the column design has no rows for the same
reason.

## Every refusal names its cause

A refusal carries the reason, taken from the field the engine decided on - not
a sentence that says "refused or never ran". An empty list is not a message: a
page that prints an empty set, or a count of zero, tells the reader nothing and
sends the next reader into the code. The bracing is the worked example: the
footing set names the unanswered direction from `ColumnsConfig.braceX/Y`, the
same field the column design refused on.

## Measured on `29793f63f`

- `flutter analyze lib test`: 1012 issues, info and warnings included.
- `test/dxf/foundation_plan_test.dart`: 8 passed, 3 failed - the fixture had
  no project grades and no bracing, so `placed.pads` was 0 of 12.

## Every claim carries its head

A red or a green without a commit is refused. Three times on 30 December an
agent reported "four reds in the column tests" and "eight reds in the base
tests" from a local tree that held its own diagnostic files, and the head was
green both times: `column_checks_test` 7/0, `column_size_loop_test` 5/0,
`column_size_published_test` 3/0 on `3df5477b6`. Each round of that costs a
work cycle.

A local tree with uncommitted files measures itself, not the branch. Say the
sha. If the red was found on a dirty tree, say that too, because on a dirty
tree a red and a green both mean nothing.

## Goldens

A golden is generated and compared on the same tree, in the same run, before
any other patch lands on it. A golden drawn on another head is a picture of
that head.

A pixel difference of up to 50 px is the font of the machine that drew it -
the same class the workflow excludes goldens for. Anything above that is
looked at as an image before it is merged.

## A commit message is a claim, and it is measured like one

`1d7a466eb` says "the design load is computed once per model" and "changes no
number". The second half is false. Over the same range the design load moved
from `1.4D + 1.6L` = 12.853 to combination 3-2 = 13.3425, which is +3.8% on
the load and +1.7% on the peak moment.

The number was later reverted for its own reason (`76a48c525`: the page the
code cited is table 2-1-20, rust requirements, and 1.50(D+L) is a BS 8110
combination), so the arithmetic is back. The lesson is not the arithmetic: a
commit that says it changes no number and then changes one is a defect to
record, not to fix quietly. When a message and the diff disagree, the diff
wins and the message is corrected in the next commit that touches the file.

## A number that changes on purpose says so where the user will see it

`0003` takes the horizontal wall spacing from a flat 200 mm to
`min(15 d_b, 200)`, capped at 150 mm by 6-5-2-2-2 (p.6-62). For a wall whose
vertical bars are 10 or 12 mm the horizontal steel grows by 19% to 33% in the
drawing and in the take-off.

That is the clause, not a regression. But a user opening an older project sees
its quantities change, and a quantity that changes with no sentence beside it
reads as a defect. Any change of this class lands with its clause named in the
interface, not only in the commit.

## A test that pins the old number is part of the patch

`0003` also carried two assertions still pinned to `T8@200` and `200`
(`wall_bars_test.dart:241` and `:332`) while the engine now answers `T8@150`.
A patch that changes a number and leaves the assertions that guard it on the
old value is not green, and the integrator does not edit another author's
assertion to make it pass. The author updates it and states, in two lines, the
old condition, the new one, and why the old number was wrong.

## The load factors are one table, and one equation of it is not in force

The factors 1.40 / 1.60 and 1.50 / 1.50 were written by hand in five places:
`load_model.dart` (its own `deadFactor`/`liveFactor` fields and `kGammaDead` /
`kGammaLive` in `loads_inputs.dart`), `panelled_beams.dart` twice, and the
combinations table. `LoadModel.factoredKnm2` now asks
`governingGravityCombination`, `frame_loads.dart` takes the factors from the
combination that governed, and the two hand-written blocks in
`panelled_beams.dart` take them from the same place. A row that prints a load
now prints the combination and says where the clause stands.

`DesignCombination.inForce` is new, and `(3-2) 1.50 (D + L)` is `false`. The
citation that carried it named pp.3-2 to 3-4, and p.3-2 of the printed code is
table 2-1-20, durability; 1.50 (D + L) while L <= 0.75 D is BS 8110's
combination. The equation stays in the table, with its number, and designs
nothing until somebody reads where the clause is written. So the design load is
`1.40 D + 1.60 L` on every building, which is what it was.

**Numbers that moved: none in the design or the bill.** The two helpers in
`panelled_beams.dart` (`panelledAverageLoad`, `panelledSlabFor`) have no caller
in `lib/` - only `panelled_beams_test.dart` calls them - so the steel take-off
is identical before and after: `steel_vs_sheet_test` prints
`Total: app 25554.15 · sheet 22427.92` on both. What moved is two assertions on
those helpers, which were pinned to the hand-written 1.50:

* `panelled_beams_test.dart`, the third panel-load example: slab 11.25 ->
  11.10 kN/m2 and W_av 14.25 -> 13.90. The lecture's (3-2) on dead 4.50 and
  live 3.0 is 1.50 (4.50 + 3.0) = 11.25; the equation in force is 1.40 x 4.50 +
  1.60 x 3.0 = 11.10, and the beam term 1.50 x 2.0 = 3.0 becomes 1.40 x 2.0 =
  2.8.
* `panelled_beams_test.dart`, the third slab example: ws 10.5 -> 10.4. Dead 4.0,
  live 3.0: 1.50 (4.0 + 3.0) = 10.5 against 1.40 x 4.0 + 1.60 x 3.0 = 10.4.

A user who opens an older project sees no quantity change from this patch. If
that ever stops being true - if one of these two helpers gets a caller - the
number that moves is the (3-2) one, down by the 1.50/1.40 ratio on the dead.
