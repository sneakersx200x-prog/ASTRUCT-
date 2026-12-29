# The reds on deck-main, by name and by reason

Measured on `d372efd5c` and `7f0e783cd`, and measured again on `59c9160f2`,
29 December 2026, with `flutter test --exclude-tags golden`. The goldens are already out of the gate:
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

## 3. Stale tests that measure something that changed (0 left)

Four tests were listed here as red on `30c6355db`, none of them opened. They are
green on `59c9160f2`: `a 300 square the engineer drew fails, on the page`
(`test/screens/columns_screen_shot_test.dart`), `the cap that fails across the
width shows both rows, and the long axis still holds`
(`test/screens/pile_cap_shear_shot_test.dart`), `the furniture in the sheet,
where it can be typed and deleted` and `the page with the sheet open: the rows,
and the drawing above them` (`test/screens/plan_editor_shot_test.dart`). Those
three files on `59c9160f2` are `+13 -0`, so the rows came off this list.

## 4. The nine open reds, with an owner each (measured `59c9160f2`, 29 December 2026)

Nothing below is a debt this file is keeping for comfort: each one names the
side that is wrong and the person who owns that side. A row that sits here for a
month is a row nobody was given.

| test | what it says | who owns it |
| --- | --- | --- |
| `the app dictionary is somebody else's debt, and it is counted` (`test/report/latin_digits_test.dart`) | the app dictionary grew to 60 Arabic-Indic entries; the last read was 53 | the dictionary's own authors: the seven entries arrived with today's bundles (the steel dictionary and the stair patch's three keys). Either the entries take Latin digits or the pin moves in the same commit |
| `the beam section and the footing plan keep the same margin` (`test/report/sheet_drawing_page_test.dart`) | `water_section_geometry.dart` draws on the sheet and the guard's list of sheet-drawing files does not include it | the water-section work that added the file, plus the guard's owner: one line in the guard's list, and the margin it checks |
| `every clause-citing note is tracked` (`test/engine/clause_promises_test.dart`) | 394 occurrences, 366 distinct, 356 tracked: ten citations arrived with no inventory row | the authors of the notes that cite them (the stair takeoff and the footings notes), and the clause-index pass that owns the inventory |
| `every clause the code cites is registered, read, or on the drift list` (`test/engine/clause_register_guard_test.dart`) | `4-2-5-4` is cited in `lib` and is in neither the register nor the drift list | the stair lap work: it cites the lap clause and needs the register row, not a drift entry |
| `every pad stands where its column is` (`test/dxf/foundation_plan_test.dart`) | a 3 x 2 bay, 5 storeys, gives **zero** pads where twelve columns stand | the footings path. Same family as the red below: the design is built without what it needs and returns nothing rather than refusing |
| `every pad on the plan has a row, and every row has a pad` (`test/dxf/foundation_plan_test.dart`) | `ListIterable.reduce` on an empty list: there is no pad to compare with the schedule | the footings path |
| `each pad is drawn at its own size, and the sizes differ` (`test/dxf/foundation_plan_test.dart`) | the design gives one pad size, expected more than one | the footings path |
| `the ink sits where the numbers say, and no further` (`test/painters/ink_anchor_test.dart`) | Manrope's `450` has a right side bearing of 0.0 where the test pins 0.30 within 0.20: a right-anchored word sits a different distance from its anchor | the font and shaper side. Red before any of today's bundles, so the question is which is wrong: the pinned 0.30 or the face |
| `every call site hands the footings the config it designs with` (`test/engine/footing_end_case_test.dart`) | `lib/screens/results/results_data.dart` has no `footingsForModel` call at all: the footings are designed on defaults nobody chose, and a default that decides a design number is the same fault as `aggregateSize` was | the footings and results path. This one is a defect, not a debt: the call comes back |

## 5. Clause-register debt, accepted with a size (2)

| test | file | state |
| --- | --- | --- |
| `every clause-citing note is tracked` | `test/engine/clause_promises_test.dart` | the inventory is 352 entries against 339 distinct notes |
| `every clause the code cites is registered, read, or on the drift list` | `test/engine/clause_register_guard_test.dart` | addresses cited in `lib` with no register row |

The clause-index pass owns these. Its register work is not in `deck-main` yet.

## 6. Arrived with the stair patch on `59c9160f2` (3)

| test | file | state |
| --- | --- | --- |
| `no engine file gains Arabic` | `test/l10n/engine_language_guard_test.dart` | `stair_detailing.dart` holds 151 Arabic lines against a ceiling of 150, `stair_deflection.dart` 25 against 18 |
| `every display literal the deck hands to tr() is a key` | `test/l10n/key_guard_test.dart` | `quantity_board.dart`'s `Concrete, stair`, `Steel, stair` and `Formwork, stair`, and one sentence in `stair_detailing.dart`, have no Arabic entry |
| (the file fails to load) | `test/plate_kernel/plate_kernel_test.dart` | `Bad state: No element` in `StairPlate._plan`, `List.first` on an empty flights list, reached from `views()` |

The stair agent owns all three and has them by name.

## 7. Tooling, not the tree (1)

`test/tool/check_gate_test.dart` ends with `Bad state: Cannot close sink while
adding stream` raised inside `flutter_tools`' `FlutterPlatform` after its first
test passes. The loader fails, not the test: the harness closes the sink under a
test that spawned a process. It is not a red on the tree and does not belong in
a fix queue.

## 8. Not shippable, measured and held back (39)

The 39 below is the count the held-back branch produced, not 39 rows waiting on
`deck-main`. It is kept as the size of that branch's debt.

The branch that carries the stair takeoff and engine patch 7 breaks the report
suite: `test/report` goes from 2 reds to 30, `column_report_test` and
`sheet_drawing_page_test` alone are `+9 -10` before the results bundle is even
merged. The cause is in that merge set, not in the results bundle. That branch
does not go to `deck-main` until the report suite is green on it.
