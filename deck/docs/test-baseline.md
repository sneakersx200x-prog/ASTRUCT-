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
