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
