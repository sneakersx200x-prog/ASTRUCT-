# One name, two owners

Names in this codebase that more than one engine owns. Nothing here is a defect
on its own; it is written down because the next reader who greps the name finds
several hits and believes they are one thing.

This file is measured, not trusted: `test/tool/name_collisions_are_live_test.dart`
reads every `path:line` below and fails when the line no longer carries the name
it is listed under, or when a name has fewer than two owners. A line number that
drifts is a stale entry, and a stale entry is worse than none, because it sends
the reader to the wrong field with confidence.

## `linkSpacingMm`

- `lib/engine/design/schedule/bar_schedules.dart:2274` — `DrawnCalls.linkSpacingMm`,
  the links' spacing read off a bar schedule row (`-S1` on a beam, `-S` on a
  column). Null when there is no links row or the row could not be counted, so
  the drawing says which absence it is instead of drawing nought.
- `lib/engine/design/foundation/tie_beam_engine.dart:91` —
  `TieBeamLinkInput.linkSpacingMm`, the spacing the tie beam engine is asked to
  lay out, default 200.
- `lib/engine/design/column/circular_column.dart:73` —
  `CircularColumnInput.linkSpacingMm`, a design input the engineer types. The
  circular column report prints it with `.round()`; there is no computation
  behind it on this path.

The report reads the third, the schedule reads the first, the tie beam reads the
second. A change to one is not a change to the others.
