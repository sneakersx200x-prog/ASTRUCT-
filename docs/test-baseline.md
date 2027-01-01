# Test baseline

## The number to compare against

**193 failing test cases, in 95 files, out of 945 test files.** Run
`53161138598`, commit `4f06e9bb1f4f`, 15:47. Measured by the integrator's run,
not by hand.

**The unit is cases, not files.** 95 files hold 193 cases, about two each, and
"95" and "193" are two numbers for the same run - quoting the wrong one is how a
baseline stops meaning anything.

**Every number in this file carries three things: its unit (cases or files), the
commit, and the run or the command that produced it.** A number without a unit
is an argument, not a measurement. The figures further down are kept with what
they measured, and none of them is comparable with this one.

**A newer run puts its number at the top of this file, and nothing is deleted.**
When `53177639946` lands, its figure goes above 193 with its own unit, commit
and run id; 193 stays where it is, with its date. The date is not decoration -
it is what shows the direction.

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

The whole suite was 661 files on `29e0fe53f`, and 945 on `4f06e9bb1f4f` (the
run above): the two counts are two commits, and the second is the one to compare
against. It has not been run file-by-file on this commit;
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
about 90 cases (the run is not recorded, so this is a reading, not a baseline).** Classified, because "red" alone sent a round of work to the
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

## Measured on `22388dd42`, 1 January

**What this number measures:** five red test cases in four files, each file run
**alone** on a clean worktree at `22388dd42` (`flutter test <one file>`). It is
not a sweep, and it is not comparable with the numbers above: the 193 is cases
over the whole suite,  "the 12 reds"
is 12 cases inside the three `footing_*` files on `29e0fe53f` (`+16 -12`), and
"the full sweep" is 38 files holding about 90 cases on `33eebac88`. Three
numbers, three scopes, three commits; a reader who takes one for the other is
measuring a tree that is gone. There is no 193 anywhere in this file.

Five reds, each run on a **clean worktree at `22388dd42`** (`git worktree add
--detach`, `flutter pub get`, then the file alone). None of them is touched by
the loads-inputs or the beam-depth patch of that evening; they are here so the
next agent does not re-diagnose them as its own.

| file | test |
|---|---|
| `test/engine/building_model_direct_uses_test.dart` | tests build a building through forTests, or state their loads |
| `test/engine/footing_paths_agree_test.dart` | both paths design a footing set |
| `test/engine/footing_paths_agree_test.dart` | what the seismic run changes, measured on the same column |
| `test/wiring/unwired_from_lib_test.dart` | no line on the register is stale |
| `test/engine/beam_item_b_face_and_span_test.dart` | a ductile-frame beam carries both rows of item (ب) |

`building_model_direct_uses_test` is the guard at `ceiling = 1` counting 5. The
four extra sites - `column_missing_beam_test`, `lateral_pair_nets_to_zero_test`,
`beam_runs_test`, `test/screens/beam_gap_shot_test` - pass no `loads:`, and the
constructor hands them `LoadModel.none` (`building_model.dart:519-521`), not the
reference building. So they are not designing on another building's loads; they
build a building with none, on purpose. Whether they convert to `forTests()` or
the guard learns the difference is an open decision, and raising the ceiling is
not it.
