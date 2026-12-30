# Test baseline

Every agent measuring "what is red" measures against this file. A number
without a commit is not a baseline: a scan taken on `153f1cf60` found eight reds
that the head had already fixed, and a whole conversion round came back because
of it. **Say which commit you measured.**

## The rule

`flutter analyze lib` does not look at `test/`. A patch reported as "analyze 0
errors" may still not compile its own tests. The check is:

    flutter analyze lib test

## Measured

| commit | scope | command | passed | failed |
|---|---|---|---|---|
| `29e0fe53f` | `lib` + `test` | `flutter analyze lib test` | — | **0 errors** |
| `29e0fe53f` | `test/dxf` | `flutter test test/dxf` | 136 | 0 |
| `29e0fe53f` | `test/engine/quantities` | `flutter test test/engine/quantities` | 75 | 0 |
| `29e0fe53f` | `test/startup` | `flutter test test/startup` | 1 | 0 |
| `29e0fe53f` | the three footing files | `flutter test test/engine/footing_*` | 16 | **12** |

The whole suite is 661 files. It has not been run file-by-file on this commit;
at roughly 90 seconds per twelve files it is about an hour and a half, and a
partial table that says what it covers beats a full one that never lands.

## The 12 reds, by name

They are the same twelve on `33eebac88` and on `29e0fe53f`: sixteen commits
landed between the two and none of them moved these. Measured clean and with
`0015` applied - `+16 -12` both times, the same names.

`test/engine/footing_end_case_test.dart`
- with the ends every column has a footing, on its own section
- without the ends the footing set is empty, and says which ends
- the refusal is the ends and not the soil, and it goes when they do

`test/engine/footing_seismic_axial_test.dart`
- the footings carry a dead at the base
- a corner column and an interior column do not get the same axial
- the shares add back to Ev
- the footings of a stated project come out with a seismic axial
- the factors the project states reach the footing
- a count nobody recorded is not a mismatch

`test/engine/footing_skipped_test.dart`
- a project with grades gets a footing under every column
- every column in the model is either designed or named
- a config short of the soil's numbers is a row that names them

## Keeping it current

A merge that changes any of these numbers updates this file in the same commit.
A stale baseline is worse than none: it is the thing that sent a round of work
to the wrong commit.

## The full sweep, 33eebac88

Measured by the plates agent on `33eebac88`: 620 ordinary test files plus 41
image files, of which 474 ordinary files were started. **38 files hold reds,
about 90 tests.** Classified, because "red" alone sent a round of work to the
wrong commit today:

**1. The fixture, not the code — about 15 files.** `footing_skipped`,
`footing_end_case`, `footing_from_columns`, `footing_lateral_wired`,
`footing_paths_agree`, `footing_seismic_axial`, `seismic_fixture`, `tie_beam`,
`floor_bands`, `beam_supports`. One cause in all of them:
`BuildingModel.forTests(...)` built from `ProjectInputs.empty()` - no project,
so the bracing is not stated, the engine refuses every column, and the test
reads zero footings as "zero". The fix is the one `0014` made: the fixture
states `columnBraceX/Y`.

**2. Real code — 2 files.** Arabic inside `lib/engine`, and a diacritic in
`l10n.dart:2447` plus two drawing files.

**3. A test asserting old wording — 7 files.** `element_fields`,
`pile_cap_service_load`, `seismic_storey_rows`, `footing_equilibrium`,
`slab_top_mesh_check`, `load_cases_closed_form`, `results_page_equals_engine`.
Each needs one line read: if the new text is more correct the test is old; if
the code lost information it is a defect.

**4. Guards over the code inventory — 3 files.** `building_model_direct_uses`,
`dead_storage_key`, `load_model_one_door`. Likely real drift, not old tests.

**5. Golden and environment — 20 tests.** Pixel differences of 0.62% to 74%.
Not a code defect, but the difference has to be looked at as an image, not as
a number.

**Before calling any red "known", ask what building the fixture builds.** Three
of today's cases were the same shape: `foundation_plan` (an empty project),
`footing_end_case` (12), `lateral_pair` (no loads). In all three the fixture
was wrong, not the code.
