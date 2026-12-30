# Engine parity table — `da8aaa1` (`integ/round-fixed`)

Measured on the tree at `da8aaa17dd5b7a78985179b6b860ea3b200bfe92` (`integ/round-fixed`,
2026-12-30 15:25 +0200, the branch tip). Supersedes the `33eebac88` cut of 2026-12-30 08:47Z:
three code engines were wired in between and one new code engine was added. Every number
below was computed from this tree, not carried over from the 27 Dec table.

**Method.** A file is *wired* only if a chain of real references reaches it from
`lib/main.dart` — an import that also names one of the imported file's declarations
(type or call), followed transitively. Screens, report builders and painters are treated
as entry points in their own right, so a file reachable only from a screen or a report is
listed separately (`ui`). A file whose only callers are tests is **not** wired.
Import-only edges with no reference are ignored, and an unused import is not an edge.
The reachability script and its cross-checks are described at the end.

## Code column

| mark | meaning |
|---|---|
| **C** | the number comes from a clause read on a printed page (clause + page in the file) |
| **C\*** | a clause is cited, but without a printed page, or the clause was not read (REVIEW) |
| **M** | mixed: the clause *and* the workbook's cells/rows are both the basis |
| **W** | copied from the workbook's cells/rows; no clause |
| **E** | engineering arithmetic with no clause behind it |
| **A** | structural analysis (a solver); the code has no clause for it |
| **T** | a printed code table, as data |
| **G** | glue / wrapper: computes nothing of its own |

## Wired column

| mark | meaning |
|---|---|
| **main** | a reference chain reaches it from `lib/main.dart` |
| **ui** | reached only from a screen, report or painter that `main.dart` does not reach |
| **test** | called from `test/` only — not wired |
| **dead** | zero calls anywhere in `lib/` |

---

## 1. Beam

| engine | files | implements the code | wired |
|---|---|---|---|
| Beam flexure and shear (rectangular) | `beam/beam_engine.dart` | **M** — transcribed `Beams` AN8–CF8 + cl 6-3-1-7 p.6-38, 8 clauses/13 pages | main → `beam_design` |
| Beam design pass (section choice) | `beam/beam_design.dart` | **M** — workbook flexure/shear + 8 clauses | main → `beam_section_geometry` → painter |
| Continuous beam analysis | `beam/continuous_beam.dart` | **A** — three-moment, no clause | main |
| Beam checks (rows) | `beam/beam_checks.dart` | **G** | main ← `results/checks_for_model` |
| Beam crack width | `beam/beam_crack.dart` | **C** — cl 4-3-2, eq 4-83…4-85, p.4-69 | main |
| Beam deflection (assembly) | `beam/beam_deflection.dart` | **C\*** — eq 4-70…4-80, equations live in `slab_deflection` | main |
| Beam deflection per line | `beam/beam_deflection_for_line.dart` | **C** — 1 clause, 2 pages | main |
| Beam charts | `beam/beam_interaction.dart` | **E** | test |
| Live-load patterning | `beam/beam_patterns.dart` | **W** — his workbook's patterning, no clause | main |
| **Corbel** | `beam/corbel_engine.dart` | **C** — 4-2-2-5, ص.4-34…4-35 | **test** |
| **Deep beam** | `beam/deep_beam_engine.dart` | **C** — 4-2-2-7-1, ص.4-40…4-42 | **test** |
| Doubly reinforced section | `beam/doubly_reinforced.dart` | **C** — 4-2-1-2-4-د, p.4-8, five conditions p.4-9 | main |
| Moment redistribution | `beam/moment_redistribution.dart` | **M** — rule + workbook rows 48/14697 | main |
| Panelled beams | `beam/panelled_beams.dart` | **C** — 6-2-4 p.6-16 (qualitative) | main → `panelled_screen` (new) |
| Panelled arithmetic | `beam/panelled_math.dart` | **E** (copy of slab/beam arithmetic) | test |
| T/L section properties | `beam/section_properties.dart` | **E** | test (imported by `beam_design`, never used) |

## 2. Column

| engine | files | implements the code | wired |
|---|---|---|---|
| Column design | `column/column_engine.dart` | **M** — `Columns` sheet chain + 11 clauses/9 pages | main → `column_report` |
| Column checks | `column/column_checks.dart` | **C** — six rows, clause + page (6-4-7-أ …) | main |
| Biaxial cross-check | `column/column_biaxial_check.dart` | **W** — `Columns` DG–DL, his sheet marks NOT VERIFIED | main |
| Circular column | `column/circular_column.dart` | **E** — no clause cited | main |
| **Column seismic detailing** | `column/column_seismic_detail.dart` | **C** — 6-8-2-2-3 p.6-84 / 6-8-2-3-2 p.6-87 | **test** |
| Effective length H0 | `column/effective_length.dart` | **C** — 6-4-5-1 p.6-45 + جدول 6-10-1 | main |
| Beams at a column (α) | `column/beams_at_column.dart` | **C\*** — Eq 6-35, no page | main → `column_engine` |
| Column config assembly | `column/columns_config_of.dart` | **G** | main |
| Column bar accessor | `column/column_bar_of.dart` | **G** | main |

## 3. Foundation

| engine | files | implements the code | wired |
|---|---|---|---|
| Isolated footings | `foundation/footing_engine.dart` | **M** — `Footings` chain + 11 clauses/13 pages | main |
| Bearing | `foundation/bearing_engine.dart` | **C** — 4-2-4-1, ص.4-49 | main |
| Combined footing + strap | `foundation/combined_footing_engine.dart` | **M** — sheet chain + 6-7-1/6-7-2 | main |
| **Combined footing rigidity** | `foundation/combined_footing_rigidity.dart` | **C** — 6-7-3-1/6-7-3-2, ص.6-73…6-74 | **test** |
| Pile cap | `foundation/pile_cap_engine.dart` | **M** — ported block by block against ECP 203-2025 | main |
| Pile cap from model | `foundation/pile_cap_from_model.dart` | **G** | main |
| Pile cap rows as checks | `foundation/pile_cap_checks.dart` | **C** — clause + page per row | main → `checks_for_model` |
| Tie beams | `foundation/tie_beam_engine.dart` | **M** — `Footings` E63–E66 estimate + 5 clauses | main |
| **Fence pad** | `foundation/fence_pad_engine.dart` | **C\*** — 1 clause, no page | **test** |
| Footing seismic equilibrium | `foundation/footing_seismic.dart` | **C** — ECP 201 8-8-2-4, p.152 | main |
| Footings from columns | `foundation/footing_from_columns.dart` | **G** | main |

## 4. Loads

| engine | files | implements the code | wired |
|---|---|---|---|
| Areal load chain | `loads/loads_engine.dart` | **W** — `Loads` sheet, cell by cell, no clause | main |
| Beam loads (P/Q) | `loads/beam_loads.dart` | **W** — `Beams` P/Q | main |
| Slab load distribution | `slab/slab_load_distribution.dart` | **W** — transcribed from cells | main |
| Load combinations | `loads/combination_engine.dart` | **C** — 3-2-1-1(b), pp.3-2…3-4, eq 3-1…3-14 | main |
| Gravity combination | `loads/gravity_combination.dart` | **C** — Table 3-1 | main |
| Project combinations | `loads/loads_combinations.dart` | **G** | main |
| Cases for a line | `loads/cases_for_line.dart` | **C\*** — eq 3-1 + wind/seismic cases | test |

## 5. Slab

| engine | files | implements the code | wired |
|---|---|---|---|
| Two-way solid slab | `slab/slab_two_way.dart` | **C** — 7 clauses/5 pages, Eq 4-82, Table 6-1 | main |
| Slab engine (waiver, min steel) | `slab/slab_engine.dart` | **M** — Table 4-10 + 12 sheet cells | main |
| Flat slab | `slab/flat_slab.dart` | **C** — 6-2-5, p.6-16 | main |
| Ribbed / hollow-block / waffle | `slab/ribbed_slab.dart` | **C** — 6-2-2 limits + α/β tables | main |
| Slab clause checks | `slab/slab_clause_checks.dart` | **C** — 6-2-1-2-3 | main |
| Concentrated load | `slab/slab_concentrated_load.dart` | **C** — 6-2-1-5-2, p.6-13 | main |
| Slab deflection | `slab/slab_deflection.dart` | **C** — eq 4-70…4-80 | main |
| Deflection row | `slab/slab_deflection_check.dart` | **G** | main |
| Slab detailing | `slab/slab_detailing.dart` | **C** — 6-2-1-3-4, p.6-9 | main |
| Thickness path | `slab/slab_thickness_path.dart` | **C** — conditions tested | main |
| Top mesh | `slab/slab_top_mesh.dart` | **C** — بند 9, ص.6-7 | main |
| **Yield line** | `slab/slab_yield_line.dart` | **C** — 6-2-1-4, p.6-10 | **test** |
| Two-way coefficient tables | `input/tools/two_way_code_coefficients.dart`, `slab_two_way_tables.dart` (workbook-generated) | **T** / **W** | main |
| Slab self weight | `slab/slab_self_weight.dart` | **E** | test |
| Panels for model / ribbed for model / schedule | `slab_panels_for_model`, `slab_ribbed_for_model`, `slab_schedule` | **G** | main |
| **Slab project design** | `slab/slab_project_design.dart` | **G** | **dead** |
| **Panel continuity** | `slab/slab_panel_continuity.dart` | **G** | **dead** |
| Waiver declarations | `slab/slab_waiver_declarations.dart` | **G** | main |

## 6. Stair

| engine | files | implements the code | wired |
|---|---|---|---|
| Stair flight | `stair/stair_engine.dart` | **W** — `Stairs` sheet order | main |
| Stair shear | `stair/stair_shear.dart` | **C\*** — slab rule 4-2-2-2 p.4-25 by analogy (no stair clause) | main |
| Stair deflection | `stair/stair_deflection.dart` | **C\*** — deemed-to-satisfy span/30 | main |
| Stair detailing | `stair/stair_detailing.dart` | **C\*** — two rules, neither a stair clause; states which is arithmetic | main |
| Stair drawings | `stair/stair_drawings.dart` | **E** (geometry) | main |
| Stair space | `stair/stair_space.dart` | **E** | main |
| Stair takeoff | `stair/stair_takeoff.dart`, `stair_quantities` | **G** | main |
| Stair bars | `stair/stair_bars.dart` | **G** | test (via `dxf/stair_dxf`) |
| **Stair board link** | `stair/stair_board_link.dart` | **G** | **dead** |

## 7. Walls

| engine | files | implements the code | wired |
|---|---|---|---|
| Walls (chapter 6-5) | `walls/walls_engine.dart` | **C** — ECP 203-2025 wall chapter | main → `walls_screen` |
| Walls (workbook) | `walls/wall_engine.dart` | **W** — `الحوائط Walls` cell by cell | main → `walls_screen` |
| Wall clauses (state answers) | `walls/wall_clauses.dart` | **C** — 6-8-3-6/6-8-3-7 p.6-93…94 | main |
| Wall interaction | `walls/wall_interaction.dart` | **C** — 6-4-2…6-4-6 | main |
| Lateral share | `walls/lateral_share.dart` | **C** — ECP 201 8-7-3-2-3 item 5, p.137 | main |
| Wall bars | `walls/wall_bars.dart` | **G** | main |
| Wall inputs | `walls/walls_inputs_of.dart` | **G** | main |

## 8. Wind and seismic

| engine | files | implements the code | wired |
|---|---|---|---|
| Wind loading | `wind/wind_engine.dart` | **C** — ECP 201 ch.7 | main |
| **Wind gates** | `wind/wind_gates.dart` | **C** — table-use conditions | **test** |
| **Wind special cases** | `wind/wind_special.dart` | **C** — 7-6-5…7-6-11 | **test** |
| Seismic actions | `seismic/seismic_engine.dart` | **C** — ECP 201 ch.8, 27 clauses | main |
| Seismic detailing | `seismic/seismic_detailing.dart` | **C** — 6-8-2-1 p.6-81 | main |
| Seismic gates | `seismic/seismic_gates.dart` | **C\*** — gate order, 13 clauses | main |
| Seismic note text | `seismic/seismic_note_text.dart` | **G** | test |

## 9. Frame and analysis

| engine | files | implements the code | wired |
|---|---|---|---|
| 3D frame solver | `frame/frame3d.dart` | **A** | main |
| 2D frame solver | `frame/frame_solver.dart` | **A** | main |
| Portal frame | `frame/portal_frame_engine.dart` | **A** + 7 clauses for its checks | main |
| Frame joint checks | `frame/frame_joint_checks.dart` | **C** — 6-8-2-3-2 p.6-87 | main |
| Joint shear (6-6) | `frame/joint_shear.dart` | **C\*** — بند 6-6, from a reference paper, all REVIEW | main |
| **Joint design** | `frame/joint_design.dart` | **C\*** | ui (painter only) |
| Seismic frame geometry | `frame/seismic_frame_geometry.dart` | **C** — 6-8-2-1 p.6-81 | main |
| Stiffness factors | `frame/stiffness_factors.dart` | **C** — 6-1(ي) p.6-1 | main |
| Line solver / stiffness kernel | `analysis/line_solver.dart`, `stiffness_kernel.dart` | **A** | kernel main, solver test |
| Closed form / arch / line shapes | `analysis/closed_form.dart`, `arch_kernel.dart`, `line_shapes.dart` | **A** | test |
| **Free shape, line envelope** | `analysis/free_shape.dart`, `line_envelope.dart` | **A** | **dead** |
| Beam solver / influence line | `frame/beam_solver.dart`, `influence_line.dart` | **A** | ui (painters, report) |
| Load cases / member graph | `frame/load_cases.dart`, `member_graph.dart` | **A** | test |
| **Load train** | `frame/load_train.dart` | **A** | **dead** |
| **Truss solver** | `frame/truss_solver.dart` | **A** | **dead** |
| Truss model / load path | `frame/truss_model.dart`, `load_path.dart` | **A** | test |

## 10. Other design modules

| engine | files | implements the code | wired |
|---|---|---|---|
| Punching | `punching/punching_engine.dart` | **M** — `Inputs` 270–295 + Eq 4-46, 6-25, 6-20…6-23 | main → `flat_slab` |
| Torsion | `torsion/torsion_engine.dart` | **C\*/E** — its own three states (codeVerified / codeUnverified / engineering) | main → `beam_design` |
| Torsion input | `torsion/torsion_input.dart` | **G** | main |
| Strut and tie | `strut_and_tie/strut_and_tie_engine.dart` | **C** — chapter 6-11 | main → `pile_cap` |
| Shrinkage steel | `shrinkage/shrinkage_steel.dart` | **C** — 4 clauses/4 pages | main |
| Water-retaining section | `misc/water_section_engine.dart` | **C** — 4-3-2-7, ص.4-73…4-75 | main → `tank_screen` |
| Column M–N interaction | `misc/column_interaction.dart` | **C** — 4 clauses/6 pages | main |
| Geotech | `geotech/geotech_engine.dart` | **E** — no ECP 203 geotech clauses; ECP 202 absent, says so | main |
| Site layout | `layout/layout_engine.dart` | **C** — 11 clauses/11 pages | main |
| Aggregate limits | `aggregate/aggregate_engine.dart` | **C** — 2025 limits on size | main |
| Bar schedules | `schedule/bar_schedules.dart` | **M** — from the designs + 14 clauses | main |
| Schedule engine | `schedule/schedule_engine.dart` | **G** | main |
| Quantities / takeoff | `quantities/*` (14 files) | **E/G** | main, except `project_cost` + `quantity_reasons` (**test**) |
| Building model / model glue | `model/*` (7 files) | **G** | main, except **`model_walls` (dead)** |

## 11. Shared code rules (`input/tools`, `section`)

| engine | files | implements the code | wired |
|---|---|---|---|
| Crack width | `input/tools/crack_width.dart` | **C** — 4-3-2, pp.4-66…4-70 | main |
| Development / lap lengths | `input/tools/development_length.dart`, `ld_code.dart` | **C** — 4-2-5-1, Eq 4-66/4-67, pp.4-50…4-51 | main |
| Anchorage ladder | `input/tools/ld_rule.dart` | **W** — `Bars!L39…N41` cell by cell | main |
| K limits | `input/tools/k_limits.dart` | **C\*** — derived from the grade | main |
| Concrete strength / modulus | `input/tools/concrete_strength.dart`, `concrete_modulus.dart`, `ec_modulus.dart` | **C** | main |
| Bar spacing / legs / stirrups | `input/tools/bar_spacing.dart`, `stirrup_legs.dart`, `stirrup_detail.dart`, `spacing_requirement.dart` | **C\*** | main |
| **Clear spacing** | `input/tools/clear_spacing.dart` | **C** — 7-3-3-1(ب), p.7-6 | **dead** |
| Column bars | `input/tools/column_bars.dart` | **C** — 6-4-7 | main |
| Foundation steel | `input/tools/foundation_steel.dart` | **C** — 6-7-1 | main |
| Flange width | `input/tools/flange_width.dart` | **W** — his workbook's rule (office rule, labelled) | main |
| Seismic zones | `input/tools/seismic_zones.dart` | **T** — ECP 201 tables 8-2, p.116/119 | main |
| Site from a coordinate | `input/site/site_resolver.dart`, `place_table.dart` (new) | **T** — table 8-2-b p.119 | main → `site_screen`, `site_report` |
| Wind tables | `input/tools/wind_tables.dart` | **T** — ECP 201 ch.7 | main |
| Live loads | `input/loads/live_load_table.dart` | **T** — ECP 201 | main |
| Covers / durability | `input/covers/cover_table.dart`, `durability_table.dart`, `cover_governs.dart` | **T/C** | main; `stair_cover` **test** |
| Ribbed two-way tables | `input/tools/slab_ribbed_two_way_tables.dart` | **T** — transcribed from the code | main |
| Workbook evaluator | `input/tools/eval_graph.dart`, `eval_value.dart`, `eq_node.dart` | **W** — reads the workbook's cells | main (`eq_node` type-only) |
| **Column reference** | `input/tools/column_reference.dart` | **W** — his reference file | **dead** |
| Section engine (7 files) | `section/*` | **E** — strain compatibility, no clause | **all test** |

---

## The two numbers

Counting **engines** (module rows above), not files. "Implements the code" = a **C**, **C\***, **M** or **T** row.

| | engines |
|---|---|
| **Engines that implement the code and are wired** | **70** |
| **Engines that implement the code and are not wired** | **11** |

Split of the 81 code engines: 56 design engines wired, 10 design engines not wired,
14 shared code rules wired, 1 shared code rule not wired. (Was 66 / 14 on `33eebac88`.)

The eleven code engines that are **not** wired, with why:

| engine | clause | wiring | why it is still unwired |
|---|---|---|---|
| Corbel | 4-2-2-5 ص.4-34…4-35 | test only | **needs an input that does not exist** — `CorbelInput` is hand-built; the project has no corbel element and no screen asks for one |
| Deep beam | 4-2-2-7-1 ص.4-40…4-42 | test only | **needs an input that does not exist** — same: `DeepBeamInput`, no deep-beam element in the model |
| Fence pad | 1 clause, no page | test only | **needs an input that does not exist** — no fence post in the building model |
| Wind special cases | 7-6-5…7-6-11 | test only | **needs an input that does not exist** — each case sits behind its own parameter and the wind screen asks for none of them |
| Combined-footing rigidity | 6-7-3-1/6-7-3-2 | test only | **needs a design decision** — the gate is already implemented inline in `combined_footing_engine.dart` (6-7-3, p.6-73); two implementations, one authority to pick |
| Clear spacing | 7-3-3-1(ب) p.7-6 | **zero calls in lib** | **needs a design decision** — `rowClearMm` / `barAreaMm2` duplicate what `bar_spacing.dart` and `spacing_requirement.dart` already do |
| Slab yield line | 6-2-1-4 p.6-10 | test only | **needs a design decision** — an alternative to the coefficient method; when it is allowed to govern is a product choice |
| Column seismic detailing | 6-8-2-2-3 / 6-8-2-3-2 | test only | **deferred work** — the ductility level it needs is already in the project (`seismic_inputs.hasDuctilityLevels`); the column path just never calls it |
| Cases for a line | eq 3-1 + wind/seismic | test only | **deferred work** — the line is still designed on one load number (1.4 D + 1.6 L) |
| Wind gates | table-use conditions | test only | **deferred work** — the gates exist and nothing asks them before a table is read |
| Joint design (6-6 / 6-8-2-3) | 6-8-2-3-2 p.6-87 | **ui only** | **deferred work** — the joint painter draws it, but the painter itself is not reached from `main.dart` |

Engines that are **not** code engines, for completeness: 11 copy the workbook or compute
with no clause (any wiring), 12 are solvers (the code has no clause for them), and 15 are
glue, wrappers or takeoff.

## File counts (the mechanical measure)

`lib/` at `da8aaa1`: **509** `.dart` files.

| | files | of which under `lib/engine/` (248) |
|---|---|---|
| reached from `main.dart` | **403** | 190 |
| reached only from a screen / report / painter | 20 | 5 |
| platform-conditional (`if (dart.library.html)`) | 4 | 0 |
| called from `test/` only | 66 | 40 |
| zero calls in `lib/` | 16 | 13 |

Not wired = 66 + 16 = **82** files; wired = **427**. (Was 94 / 408 on `33eebac88`.)

## How this was measured

- Parsed all 509 `lib/` files and the `test/` tree: imports, exports, parts, top-level
  declarations, and identifiers with comments and string literals stripped.
- Edge A→B requires A to import B **and** name one of B's declarations (a call or a type),
  so an unused import is not an edge. Duplicate names across files resolve to the one the
  importing file actually imports.
- Roots: `lib/main.dart`; then `lib/screens/`, `lib/report/`, `lib/painters/` as the
  `ui` roots the brief allows.
- Cross-checks: (1) every not-wired file was re-tested for a text reference from a wired
  file; three flagged cases were read and settled — `beam_checks` (called from
  `checks_for_model`, main), `slab_waiver_declarations` (called from `slab_screen:371`,
  main), `eq_node` (used as a type in `report_doc`, main, type-only). Two stayed
  not-wired and are genuine: `beam/section_properties.dart` is imported by
  `beam_design.dart` and never used, and `quantity_reasons.dart`'s only public function
  has no caller. (2) A second copy of the project store exists in the engine tree
  (`engine/input/project/project_store.dart`, `storage/project_files*.dart`) and is dead:
  the app uses `lib/state/project_store.dart` and `lib/state/project_files.dart`.
- **Conditional imports:** four files (`project_files_web`, `apk_download_web`,
  `release_source_web`, `feedback_files_web`) are the web branch of an
  `import ... if (dart.library.html) ...` line. A static pass sees no importer, but they
  are part of the web build, so they are counted as wired, not dead.

**Not verified here:** whether a wired engine's numbers are *correct*; this table records
where each number comes from and whether the app can reach it. A "C" mark means the file
cites a clause and a printed page — it does not re-check that the clause says what the
file claims.
