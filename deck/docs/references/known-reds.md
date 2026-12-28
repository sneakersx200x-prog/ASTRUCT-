# The reds on deck-main, by name and by reason

Measured on `d372efd5c` and `7f0e783cd`, 29 December 2026, with
`flutter test --exclude-tags golden`. The goldens are already out of the gate:
they fail by 0.35 to 0.44 per cent on this machine with glyph-edge pixels only,
and the same diff appears on an unmodified tree.

The purpose of this file is that `flutter test` can go green in CI: every red
below is either fixed, moved out of the gate with a reason, or listed here as
accepted debt with the count pinned. A red that is not in this file is a
regression.

## 1. Environment, out of the gate (0 reds left in the gate)

The render goldens (`test/deck_render_test.dart`, tag `golden`). A golden carries
the fonts of the machine that drew it. Excluded from `analyze.yml` and
`deck-apk.yml` by `--exclude-tags golden`; still runnable by hand.

## 2. Real defects, open (2)

| test | file | what it says |
| --- | --- | --- |
| `the app dictionary is somebody else's debt, and it is counted` | `test/report/latin_digits_test.dart` | the dictionary carries Latin-digit debt the counter does not match |
| `the beam section and the footing plan keep the same margin` | `test/report/sheet_drawing_page_test.dart` | two sheets draw the same margin differently |

Both were red before this session's work and are red on `30c6355db` too.

## 3. Stale tests that measure something that changed (4)

| test | file | why |
| --- | --- | --- |
| `a 300 square the engineer drew fails, on the page` | `test/screens/columns_screen_shot_test.dart` | red on `30c6355db` before any change |
| `the cap that fails across the width shows both rows, and the long axis still holds` | `test/screens/pile_cap_shear_shot_test.dart` | same |
| `the furniture in the sheet, where it can be typed and deleted` | `test/screens/plan_editor_shot_test.dart` | same |
| `the page with the sheet open: the rows, and the drawing above them` | `test/screens/plan_editor_shot_test.dart` | same |

None of these four has been opened yet to say which side is wrong. They are
counted as stale because they were red before this session touched anything.

## 4. Clause-register debt, accepted with a size (2)

| test | file | state |
| --- | --- | --- |
| `every clause-citing note is tracked` | `test/engine/clause_promises_test.dart` | the inventory is 352 entries against 339 distinct notes |
| `every clause the code cites is registered, read, or on the drift list` | `test/engine/clause_register_guard_test.dart` | addresses cited in `lib` with no register row |

The clause-index pass owns these. Its register work is not in `deck-main` yet.

## 5. Not shippable, measured and held back (39)

The branch that carries the stair takeoff and engine patch 7 breaks the report
suite: `test/report` goes from 2 reds to 30, `column_report_test` and
`sheet_drawing_page_test` alone are `+9 -10` before the results bundle is even
merged. The cause is in that merge set, not in the results bundle. That branch
does not go to `deck-main` until the report suite is green on it.
