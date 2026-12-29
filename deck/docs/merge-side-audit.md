# Which side each merge took

The record of every file both sides changed in a merge on this branch, and the side the merge kept.
`OURS` is a place where the merge kept this branch and dropped theirs: each one needs the reason
it was right, written beside it. `THEIRS` and `MIXED` took their work. Regenerate this file with the
script in the commit that added it rather than editing it by hand.

## The reasons, for every file the merges kept ours

- `deck/lib/l10n/l10n.dart` — their branches were cut from `d05a74b7` and never saw the plates, the rules delta or the stair work; their file is 128 keys behind, so taking it drops keys and a key-level union does not compile. Kept ours five times; their dictionary changes are re-run on this tree by their owner.
- `deck/lib/engine/design/walls/wall_engine.dart` — their side still printed the coupling sentence in English inside the engine, so taking theirs puts seven Arabic lines back and raises the ceiling in the same commit.
- `deck/lib/engine/design/stair/stair_deflection.dart`, `stair_detailing.dart`, `deck/lib/engine/input/loads/live_load_table.dart`, `deck/test/engine/clause_promises_test.dart` — the stair guard stack is the newer conversion; their side still carries the Arabic inline.
- `deck/test/engine/clause_promise_inventory.dart` — kept ours three times, which is why eight entries now have no note behind them: five from `wall_engine` after the coupling conversion and three from `strut_and_tie_engine`, `beam_engine` and `pile_cap_engine`. The inventory is rebuilt from the tree by its owner.
- `deck/lib/plate_kernel/plate_kernel.dart`, `deck/lib/screens/inputs/walls_section.dart`, `deck/lib/screens/inputs_screen.dart` — the plates bundle is the later rewrite of the same files.
- `deck/lib/engine/results/project_reading.dart`, `deck/specs/findings.md`, `deck/docs/references/clause-state.tsv` — our side carries the entries the other side had already deleted.

## c7fa62806 — Merge remote-tracking branch 'refs/remotes/aggO/tip' into integ/round

- `THEIRS` — deck/lib/dxf/sheet_register.dart
- `MIXED` — deck/lib/l10n/l10n.dart
- `THEIRS` — deck/lib/screens/foundation/footings_screen.dart
- `MIXED` — deck/lib/widgets/check_row.dart
- `THEIRS` — deck/test/dxf/foundation_plan_test.dart
- `THEIRS` — deck/test/engine/footing_end_case_test.dart

## 3d7ca18d4 — walls: the merge keeps the key conversion, because their side still prints the sentence

- `OURS` — deck/lib/engine/design/walls/wall_engine.dart
- `MIXED` — deck/lib/l10n/l10n.dart

## 8b79b9b0f — Merge remote-tracking branch 'refs/remotes/plate3/b' into integ/round

- `THEIRS` — deck/lib/dxf/dxf_document.dart
- `THEIRS` — deck/lib/dxf/sheet_compose.dart
- `THEIRS` — deck/lib/engine/input/text/language.dart
- `OURS` — deck/lib/l10n/l10n.dart
- `THEIRS` — deck/lib/plate_kernel/src/generators/stair_plate.dart
- `THEIRS` — deck/lib/report/report_shell.dart
- `THEIRS` — deck/test/plate_kernel/measured_register_test.dart

## 856b2073b — Merge remote-tracking branch 'refs/remotes/slabb3/slab/62123-deck' into integ/round

- `MIXED` — deck/lib/engine/design/aggregate/aggregate_engine.dart
- `MIXED` — deck/lib/engine/design/seismic/seismic_detailing.dart
- `MIXED` — deck/lib/engine/design/seismic/seismic_engine.dart
- `OURS` — deck/lib/engine/design/stair/stair_deflection.dart
- `OURS` — deck/lib/engine/design/stair/stair_detailing.dart
- `MIXED` — deck/lib/engine/design/walls/walls_engine.dart
- `OURS` — deck/lib/engine/input/loads/live_load_table.dart
- `MIXED` — deck/lib/engine/results/pending_clauses.dart
- `MIXED` — deck/lib/l10n/l10n.dart
- `MIXED` — deck/test/engine/clause_promise_inventory.dart
- `OURS` — deck/test/engine/clause_promises_test.dart

## 1b29f2553 — Merge branch 'stair/stack' into integ/round

- `OURS` — deck/docs/clause-readings.md
- `THEIRS` — deck/lib/engine/design/stair/stair_deflection.dart
- `MIXED` — deck/lib/engine/design/stair/stair_detailing.dart
- `MIXED` — deck/lib/l10n/l10n.dart
- `OURS` — deck/test/engine/clause_promise_inventory.dart
- `OURS` — deck/test/engine/clause_promises_test.dart
- `THEIRS` — deck/test/l10n/engine_arabic_baseline.txt
- `MIXED` — deck/test/l10n/engine_language_guard_test.dart
- `OURS` — deck/test/plate_kernel/plate_kernel_test.dart

## 159b8ec5e — Merge remote-tracking branch 'refs/remotes/plateb2/tip' into integ/round

- `OURS` — deck/lib/l10n/l10n.dart
- `THEIRS` — deck/lib/plate_kernel/src/generators/stair_plate.dart
- `THEIRS` — deck/test/plate_kernel/measured_register_test.dart

## 3989f784b — Merge remote-tracking branch 'refs/remotes/slabb/tip' into integ/round

- `THEIRS` — deck/lib/engine/design/slab/slab_clause_checks.dart
- `THEIRS` — deck/lib/engine/design/slab/slab_two_way.dart
- `THEIRS` — deck/lib/engine/results/check.dart
- `THEIRS` — deck/lib/engine/results/checks_for_model.dart
- `OURS` — deck/lib/engine/results/project_reading.dart
- `MIXED` — deck/lib/l10n/l10n.dart
- `MIXED` — deck/lib/screens/results/quantities_screen.dart
- `MIXED` — deck/lib/screens/results/results_data.dart
- `THEIRS` — deck/lib/screens/slab/slab_screen.dart
- `MIXED` — deck/lib/shell/routes.dart
- `THEIRS` — deck/specs/check-coverage.json
- `OURS` — deck/specs/findings.md
- `THEIRS` — deck/specs/verification-rows.json
- `THEIRS` — deck/test/engine/check_note_language_test.dart
- `OURS` — deck/test/engine/clause_promise_inventory.dart
- `THEIRS` — deck/test/engine/slab_top_mesh_check_test.dart
- `THEIRS` — deck/test/l10n/engine_language_guard_test.dart
- `THEIRS` — deck/test/verification_census_test.dart

## 72ab27ef6 — Merge branch 'fix/aggregate-size-not-entered' into merges/big

- `MIXED` — deck/lib/l10n/l10n.dart
- `MIXED` — deck/lib/screens/inputs_screen.dart

## b8e5752c2 — plates/final on the merge: their plate files wholesale, the stair tests kept

- `THEIRS` — deck/docs/references/bbs-handoff.md
- `THEIRS` — deck/docs/references/ecp203-readings.md
- `MIXED` — deck/lib/dxf/sheet_compose.dart
- `THEIRS` — deck/lib/dxf/sheet_frame.dart
- `MIXED` — deck/lib/dxf/sheet_register.dart
- `THEIRS` — deck/lib/engine/design/model/footings_for_3d.dart
- `THEIRS` — deck/lib/engine/design/walls/walls_inputs_of.dart
- `MIXED` — deck/lib/l10n/l10n.dart
- `THEIRS` — deck/lib/plate_kernel/bridge/bar_rows.dart
- `THEIRS` — deck/lib/plate_kernel/bridge/footing_rows.dart
- `THEIRS` — deck/lib/plate_kernel/bridge/model_rows.dart
- `THEIRS` — deck/lib/plate_kernel/bridge/plate_bridge.dart
- `THEIRS` — deck/lib/plate_kernel/bridge/reference_building.dart
- `THEIRS` — deck/lib/plate_kernel/bridge/wall_rows.dart
- `THEIRS` — deck/lib/plate_kernel/claude/bar_schedule_table.dart
- `OURS` — deck/lib/plate_kernel/plate_kernel.dart
- `THEIRS` — deck/lib/plate_kernel/src/bbs/bbs_csv.dart
- `THEIRS` — deck/lib/plate_kernel/src/bbs/bbs_from_kernel.dart
- `THEIRS` — deck/lib/plate_kernel/src/bbs/bbs_shape_index.dart
- `THEIRS` — deck/lib/plate_kernel/src/bbs/cut_plan.dart
- `THEIRS` — deck/lib/plate_kernel/src/bbs/shape_sketch.dart
- `THEIRS` — deck/lib/plate_kernel/src/bbs/sketch_entities.dart
- `THEIRS` — deck/lib/plate_kernel/src/emit.dart
- `THEIRS` — deck/lib/plate_kernel/src/generators/column_plan_plate.dart
- `THEIRS` — deck/lib/plate_kernel/src/generators/footing_plate.dart
- `THEIRS` — deck/lib/plate_kernel/src/generators/general_plan.dart
- `THEIRS` — deck/lib/plate_kernel/src/generators/general_schedule_plate.dart
- `THEIRS` — deck/lib/plate_kernel/src/generators/schedule_table.dart
- `THEIRS` — deck/lib/plate_kernel/src/generators/slab_plan_plate.dart
- `THEIRS` — deck/lib/plate_kernel/src/generators/stair_plate.dart
- `THEIRS` — deck/lib/plate_kernel/src/layout.dart
- `THEIRS` — deck/lib/plate_kernel/src/paper.dart
- `THEIRS` — deck/lib/plate_kernel/src/plate_view.dart
- `THEIRS` — deck/lib/plate_kernel/src/register.dart
- `THEIRS` — deck/lib/plate_kernel/src/scale.dart
- `OURS` — deck/lib/screens/inputs/walls_section.dart
- `OURS` — deck/lib/screens/inputs_screen.dart
- `THEIRS` — deck/lib/screens/plates/plate_sheets_screen.dart
- `THEIRS` — deck/test/dxf/bar_schedule_test.dart
- `THEIRS` — deck/test/dxf/column_details_test.dart
- `THEIRS` — deck/test/dxf/pile_cap_dxf_test.dart
- `MIXED` — deck/test/dxf/sheet_register_test.dart
- `THEIRS` — deck/test/plate_kernel/bbs_csv_test.dart
- `THEIRS` — deck/test/plate_kernel/bbs_from_kernel_test.dart
- `THEIRS` — deck/test/plate_kernel/bbs_shape_index_test.dart
- `THEIRS` — deck/test/plate_kernel/bbs_table_cell_test.dart
- `THEIRS` — deck/test/plate_kernel/beam_plate_test.dart
- `THEIRS` — deck/test/plate_kernel/bridge_test.dart
- `THEIRS` — deck/test/plate_kernel/claude_schedule_test.dart
- `THEIRS` — deck/test/plate_kernel/column_plate_test.dart
- `THEIRS` — deck/test/plate_kernel/composer_scale_test.dart
- `THEIRS` — deck/test/plate_kernel/cut_plan_test.dart
- `THEIRS` — deck/test/plate_kernel/measured_register_test.dart
- `THEIRS` — deck/test/plate_kernel/model_rows_test.dart
- `MIXED` — deck/test/plate_kernel/plate_kernel_test.dart
- `THEIRS` — deck/test/plate_kernel/plate_marks_test.dart
- `THEIRS` — deck/test/plate_kernel/register_test.dart
- `THEIRS` — deck/test/plate_kernel/schedule_cell_test.dart
- `THEIRS` — deck/test/plate_kernel/schedule_table_test.dart
- `THEIRS` — deck/test/plate_kernel/shape_sketch_test.dart
- `THEIRS` — deck/test/plate_kernel/sketch_entities_test.dart
- `THEIRS` — deck/test/plate_kernel/slab_plate_test.dart
- `THEIRS` — deck/tool/measure_plates.dart

## 6b70cbc2b — Merge branch 'fix/aggregate-size-not-entered' into merges/big

- `MIXED` — deck/lib/l10n/l10n.dart
- `MIXED` — deck/lib/screens/inputs_screen.dart

## a952b4e81 — Merge branch 'fix/aggregate-size-not-entered' into merges/big

- `MIXED` — deck/lib/l10n/l10n.dart
- `MIXED` — deck/lib/screens/inputs_screen.dart
- `MIXED` — deck/test/l10n/engine_language_guard_test.dart

## cae41517f — Merge branch 'steel/on-59' into merges/big

- `MIXED` — deck/specs/findings.md

## 3a7bb2e06 — slab 05095bc9 on the merge: the slab's Arabic notes and the stair ceilings

- `MIXED` — deck/lib/engine/results/project_reading.dart
- `MIXED` — deck/lib/l10n/l10n.dart
- `MIXED` — deck/test/l10n/engine_language_guard_test.dart

## d552f85b9 — steel-on-59 head (8a1d163a) on the merge: FootingsConfig has no default

- `OURS` — deck/docs/references/clause-state.tsv
- `MIXED` — deck/lib/engine/design/foundation/footing_engine.dart
- `MIXED` — deck/specs/findings.md
- `MIXED` — deck/test/engine/footing_skipped_test.dart

## a38aac037 — Merge branch 'fix/footing-plan-refusal' into merges/big

- `MIXED` — deck/lib/dxf/sheet_compose.dart
- `MIXED` — deck/lib/dxf/sheet_frame.dart
- `MIXED` — deck/lib/engine/design/loads/beam_loads.dart.orig
- `MIXED` — deck/lib/l10n/l10n.dart
- `MIXED` — deck/lib/l10n/l10n.dart.orig

## 6b15e2409 — Merge branch 'slab/62123-deck' into merges/big

- `MIXED` — deck/specs/findings.md
- `MIXED` — deck/test/engine/clause_promise_inventory.dart

## d3cfd00cf — footing-plan-refusal on the big merge

- `MIXED` — deck/lib/screens/foundation/footings_screen.dart
- `MIXED` — deck/lib/screens/results/results_data.dart
- `MIXED` — deck/test/engine/footing_end_case_test.dart

## b2848b11b — big merge: plates-nts + steel-final on d05a74b7e

- `THEIRS` — deck/lib/engine/results/pending_clauses.dart
- `MIXED` — deck/lib/engine/results/project_reading.dart
- `MIXED` — deck/test/engine/clause_promise_inventory.dart
- `THEIRS` — deck/test/engine/clause_promises_test.dart


## Two things to know before you run the tests here

- **Run with `--concurrency 4`.** At 8 the box reports scattered `loading [E]` on files that pass on their own. That is box pressure, not a code fault, and it has been mistaken for one.
- **A test that checks a number against a constant cannot catch that constant being wrong.** The column lap test measured the storey splice against `kColumnLapPerBarM`, so the constant could be 42% short on a 25 mm bar and the test stayed green. When a test's expectation is the same value the code uses, it proves the value is used, not that it is right.

## A ceiling that describes a number the file never had is not a guard

`seismic_detailing.dart` carried a ceiling of 65 Arabic lines while the file held 75 before anyone touched it, and `aggregate_engine.dart` carried 98 against 138. A guard that was already red teaches the people reading it that red is the normal state, which is the same failure as a page labelled 900 dpi that is really 400: a number that claims to be a check and is not one. When you set a ceiling, set it to what you measured, and when you find one that was never true, say so rather than raising it quietly.

## The citation register is generated, twice over

`deck/tool/citations.txt` is the source. `deck/tool/gen_clause_readings.py` reads it and writes `deck/docs/clause-readings.md` and `deck/lib/engine/references/clause_addresses.g.dart`; `deck/docs/references/contents-ch6.tsv` is a second input. Editing either generated file by hand is undone by the next run, so a wrong clause number is fixed in `citations.txt` and regenerated.

`python3 tool/gen_clause_readings.py --check` fails when a generated file is stale, which is the only way to know the fix went in at the source.

Four layers in this project each believed it was the source: a register generated from a register generated from a register is a wrong number that enters at the bottom and arrives at the top looking like a fact.

### The counter matters as much as the ceiling

The first version of the table above counted every line holding an Arabic letter and reported seven ceilings as wrong. The guard does not count that way: `test/l10n/arabic_scan.dart` skips comments and allows a clause item's letter (`item: 'أ'`, `(ب)`, `6-11-3-2-2-هـ`). Counted with the guard's own rule, 48 of the 52 ceilings matched exactly and four were wide. A raw count makes every ceiling look broken and hides the four that are.

If the guard's counter cannot be called from outside the guard, that is a defect in the guard: a counter that can only be run by hand gets run by hand, and a hand count is wrong the first time the rule has an exception.

## Every ceiling, measured

The rule: a ceiling is written from a count taken on the tree, never from a number in someone's head, and a ceiling with no commit saying where it came from is deleted.

Measured on `5b7be9fba`, the tree this round started from, with the guard's own rule (comments skipped, a clause item's letter allowed): 48 of 52 ceilings matched the file exactly. Four were wider than the file they guard, which is the dangerous direction because a wide ceiling lets a leak through without a red:

| ceiling | real | slack | file |
|---|---|---|---|
| 62 | 45 | 17 | `lib/engine/design/slab/slab_clause_checks.dart` |
| 10 | 8 | 2 | `lib/engine/design/quantities/member_inventory.dart` |
| 123 | 122 | 1 | `lib/engine/design/seismic/seismic_engine.dart` |
| 1 | 0 | 1 | `lib/engine/design/beam/panelled_math.dart` |

At the head of this branch the same measurement shows 11 files with slack and two over their ceiling: `aggregate_engine` 101/98 and `seismic_detailing` 81/65. Both of those were exact on `5b7be9fba`, so the growth is this round's work and belongs to the files' owners.

## The analyze gate counts errors and stays quiet about the rest

`flutter analyze` on this tree reports **0 errors and 769 warnings+info**. The gate greps `^ *error`, so it prints "0 errors" and a reader hears "clean". Both numbers are true and only one is printed, which is the same defect as a guard that counts its skipped work and does not say the number.

The gate stays on errors: widening it to warnings would make it red on the first day and a gate people switch off is worse than a narrow one. What changes is that the line printed with the result carries both numbers.

`lib/engine/design/walls/wall_engine.dart` carries 11 `unnecessary_non_null_assertion` warnings (949:63, 949:77, 1174:24, 1174:72, 1178:52, 1182:64, 1386:43, 1387:26, 1393:42, 1397:98, 1398:72) that predate this round. They are debt, recorded here by number and line, not repaired tonight.

## The gate is the whole tree, and it prints four numbers

`tool/check.sh` already ran `flutter test` over everything. What was missing was the number: it printed "check: green" or failed, and a run over one folder prints exactly the same verdict as a run over the tree. So "all gates green" was true of the folders that were run and read as true of the tree, and thirteen reds sat underneath it until CI ran the whole suite and said `2532 passed · 13 failed · 1 skipped`.

It now prints `tests: N passed · M failed · K skipped · T total`, and a run that printed no count exits non-zero rather than reading as a pass. Folder runs are a quick look before pushing; the whole tree is the gate, and CI is the judge, because CI is what caught this.
