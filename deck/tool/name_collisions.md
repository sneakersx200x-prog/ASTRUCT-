# One name, two owners

Names in this codebase that two different engines own. Nothing here is a defect
on its own; it is written down because the next reader who greps the name finds
two hits and believes they are one thing.

## `linkSpacingMm`

- `lib/engine/design/schedule/bar_schedules.dart` — `DrawnCalls.linkSpacingMm`,
  the links' spacing read off a bar schedule row (`-S1` on a beam, `-S` on a
  column). Null when there is no links row, so the drawing says the call has
  none instead of drawing nought.
- `lib/engine/design/foundation/tie_beam_engine.dart:91` —
  `TieBeamLinkInput.linkSpacingMm`, the spacing the tie beam engine is asked to
  lay out, default 200.
- `lib/engine/design/column/circular_column.dart:73` —
  `CircularColumnInput.linkSpacingMm`, a design input the engineer types. The
  circular column report prints it with `.round()`; there is no computation
  behind it on this path.

The report reads the third, the schedule reads the first, the tie beam reads the
second. A change to one is not a change to the others.
