# مكتوب ومش موصول — written, and no live path reaches it

103 files under `deck/lib` are not reached from `lib/main.dart`: 73 that should be wired, 30 that a live file has replaced, 0 that can go. 30240 lines of code.

This page is generated from `test/wiring/unwired.txt`, which is the source of truth, and `test/wiring/unwired_from_lib_test.dart` is the guard: a file under lib that nothing reaches and this register does not name fails the build, and so does a line here whose file is reached again. The list only shrinks by wiring or deleting, never by editing the number in this paragraph.

**Dead here means unreachable from `lib/main.dart`,** not "imported by nobody". On 30 December, 47 of the 105 were imported by another lib file - by another dead one. `lib/dxf/sheet_compose.dart` had fifteen importers and not one of them was reachable, so counting imports called the whole drawing line wired.

## What each decision means

- **wire** (73) — مكتوب ومش موصول: the code is there and no live path calls it. The reason names what would call it.
- **superseded** (30) — a live file does this job now. It can go when the owner of the drawing line says so; until then it stays, and the register says why.
- **remove** (0) — nothing needs it and nothing holds a clause in it.

## `lib/ (the root)` — 2

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `beam_guide.dart` | 97 | wire | the beams' clause guide (10 clauses, same shape as wall_guide.dart, which is live through screens/walls_clause_guide_screen.dart); it has no screen and no route, so the beam clauses reach the engineer only through the walls guide |
| `release_identity.dart` | 28 | wire | the certificate the app is signed with, as an identity; only its own test reads it, so the app never shows what it is signed with |

## `lib/diagnostics/` — 3

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `diagnostics/feedback_files_io.dart` | 78 | wire | where a defect report is written on the phone; only feedback_store.dart imports it and feedback_store.dart has no screen, so no report can be written |
| `diagnostics/feedback_files_web.dart` | 30 | wire | the browser's defect report, behind the same interface; same gap as the io file, no screen calls the store |
| `diagnostics/feedback_store.dart` | 101 | wire | the folder of defect reports the app owns; nothing in the app opens it, and there is no button that sends a report |

## `lib/dxf/` — 17

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `dxf/bar_schedule_dxf.dart` | 203 | superseded | the general bar schedule as DXF; the kernel draws it (plate_kernel/src/generators/general_schedule_plate.dart) and screens/plates/plate_sheets_screen.dart exports it; only test/dxf/bar_schedule_test.dart imports this |
| `dxf/beam_dxf.dart` | 353 | superseded | one beam line as a shop drawing; the kernel's beam plate does this now (plate_kernel/src/generators/beam_plate.dart); imported only by its own test |
| `dxf/column_details_dxf.dart` | 186 | superseded | column sections as details; the kernel's column_plate.dart and column_plan_plate.dart draw them; imported only by its own test |
| `dxf/column_dxf.dart` | 393 | superseded | one column as a shop drawing; the kernel's column plate replaces it; its importers are plate_build.dart (itself superseded) and a test |
| `dxf/combined_footing_dxf.dart` | 630 | superseded | a combined footing as a shop drawing; the kernel's footing plate draws the pads the engine designed; imported by plate_build.dart and tests only |
| `dxf/footing_dxf.dart` | 382 | superseded | one footing as a shop drawing, replaced by the kernel's footing plate; imported by plate_build.dart and a test |
| `dxf/foundation_plan_dxf.dart` | 419 | superseded | the foundation plan on the building grid; the kernel's general_plan.dart and the footing bridge draw it; imported by plate_build.dart and a test |
| `dxf/pile_cap_dxf.dart` | 706 | superseded | a pile cap as a shop drawing, replaced by plate_kernel/src/generators/pile_plates.dart; eight tests import this file and no screen does |
| `dxf/pile_layout_dxf.dart` | 369 | superseded | S-04, the pile layout, and the note it prints is now the kernel's pile plate; imported only by its own test |
| `dxf/plate_build.dart` | 487 | superseded | builds a plate from the model before anything is written; the kernel's bridge/plate_bridge.dart is that builder now, and this file is imported only by tests |
| `dxf/plate_paper.dart` | 67 | superseded | the paper a sheet is printed on, read from the old register; the kernel's src/paper.dart and register.dart carry the paper and the scale |
| `dxf/ribbed_slab_dxf.dart` | 221 | superseded | the ribbed panel as a DXF; the kernel's slab_plate.dart draws the slab plates; its clause note has to be checked against the kernel's plate before this file goes |
| `dxf/sheet_compose.dart` | 1085 | superseded | composes one element's drawing into a sheet frame at a standard scale; plate_kernel/src/plate_view.dart and bridge/plate_bridge.dart compose the sheets the app exports, so this 1085-line composer is the retired one |
| `dxf/sheet_register.dart` | 358 | superseded | the set's plates in reading order with their S numbers; the register moved to plate_kernel/src/register.dart, whose own header says it left this file because nothing imported it |
| `dxf/slab_dxf.dart` | 213 | superseded | the slab's shop drawing as DXF; the kernel's slab_plate.dart and slab_plan_plate.dart draw them; imported only by tests |
| `dxf/stair_dxf.dart` | 585 | superseded | one stair flight as a shop drawing; the kernel's stair_plate.dart draws the flight the plates page exports; its clause note has to be checked against the kernel's plate first |
| `dxf/wall_dxf.dart` | 530 | superseded | a wall as elevation and plan; the kernel's wall_plate.dart draws it and bridge/wall_rows.dart feeds it; nothing imports this one but a test |

## `lib/engine/design/analysis/` — 7

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/analysis/arch_kernel.dart` | 160 | wire | the three-hinged and two-hinged arch solved by statics; no screen offers an arch, so the only caller is its own closed-form test |
| `engine/design/analysis/axial_convention.dart` | 30 | wire | which way an axial force points, written once for the frame and the truss; the internal-forces screen does not read it, so the convention is only asserted in a test |
| `engine/design/analysis/closed_form.dart` | 472 | wire | the closed-form answers the screen checks itself against; the frame screen compares nothing against them today |
| `engine/design/analysis/free_shape.dart` | 250 | wire | a line the engineer draws: nodes, members, supports; the line editor screens that would hold it are on the line-free-* branches and none of them has landed |
| `engine/design/analysis/line_envelope.dart` | 310 | wire | the envelope of N, Q and M a section can see; it has no importer at all and the branch line-envelope exists for it |
| `engine/design/analysis/line_shapes.dart` | 322 | wire | the load shapes the screen offers; it is the table free_shape.dart and the solver read, and it reaches neither |
| `engine/design/analysis/line_solver.dart` | 1106 | wire | the 2D direct-stiffness solver for a line of nodes and members (1106 lines); the internal-forces screen solves elsewhere, so this solver is the one the line editor is meant to call |

## `lib/engine/design/beam/` — 5

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/beam/beam_interaction.dart` | 244 | wire | the beam's flexure and shear charts from the beam engine's own arithmetic; the beams screen draws no chart, so the charts exist only for a test |
| `engine/design/beam/corbel_engine.dart` | 352 | wire | a corbel: 4-2-2-5, ص.4-34..4-35, ten clause references and a design; no screen offers a corbel and only its own test calls it |
| `engine/design/beam/deep_beam_engine.dart` | 672 | wire | a deep beam: 4-2-2-7-1, ص.4-40..4-42, the shear model that changes when span/depth falls under the clause; the beams screen classifies deep beams but does not run this engine |
| `engine/design/beam/panelled_beams.dart` | 1148 | wire | panelled beams (الكمرات المتقاطعة), 1148 lines and fifteen clause references; branches panelled-beams and panelled-engine exist and neither has landed, so the module is written and unreachable |
| `engine/design/beam/panelled_math.dart` | 156 | wire | the arithmetic the panelled module stands on; reachable only through panelled_beams.dart, which is itself unreachable |

## `lib/engine/design/column/` — 1

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/column/column_seismic_detail.dart` | 546 | wire | the column's seismic detailing held to the frame's ductility grade, six clause references; the columns screen does not call it, so the detailing rules only exist for a test |

## `lib/engine/design/foundation/` — 2

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/foundation/combined_footing_rigidity.dart` | 168 | wire | rigid-or-flexible: the test of 6-7-3-2 read off ص.6-74, six clause references; the combined footing screen designs the footing without asking this question |
| `engine/design/foundation/fence_pad_engine.dart` | 178 | wire | a fence post's pad: soil pressure and the plain-concrete check, six clause references; no screen offers a fence pad |

## `lib/engine/design/frame/` — 10

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/frame/beam_model.dart` | 192 | wire | beams for the internal-force (N, Q, M) screen and its influence line; the screen that would read it is on the line-free-* branches |
| `engine/design/frame/beam_solver.dart` | 581 | wire | the Euler-Bernoulli beam solver behind the internal-force screen; imported only by the frame files that are themselves unreachable |
| `engine/design/frame/influence_line.dart` | 189 | wire | influence lines for one unit load travelling a span; the influence branch work has not landed |
| `engine/design/frame/joint_design.dart` | 269 | wire | one beam-column joint designed: shear, confinement, anchorage; the joint screen work is on deck/frame-joint and has not landed |
| `engine/design/frame/load_cases.dart` | 219 | wire | the design envelope of the worst and least load case; imported only by its own tests, so the envelope the screen shows is built elsewhere |
| `engine/design/frame/load_path.dart` | 80 | wire | the path a unit load walks along an influence line; reachable only from truss_solver.dart, which nothing imports |
| `engine/design/frame/load_train.dart` | 86 | wire | a travelling load train: several loads moving together at fixed spacings; it has no importer and the loads screen has no train |
| `engine/design/frame/member_graph.dart` | 134 | wire | which columns a drawn member actually reaches; only a test reads it, so the drawn member and the model are not joined anywhere in the app |
| `engine/design/frame/truss_model.dart` | 64 | wire | plane trusses for the internal-force screen; imported only by load_path.dart and truss_solver.dart, both unreachable |
| `engine/design/frame/truss_solver.dart` | 368 | wire | the plane-truss direct-stiffness solver; it has no importer at all |

## `lib/engine/design/loads/` — 1

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/loads/cases_for_line.dart` | 93 | wire | the cases one line is designed on, split out of the load it carries; imported only by its closed-form test, so the line design runs on another path |

## `lib/engine/design/misc/` — 1

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/misc/frame_beam_pass.dart` | 172 | wire | the frame and the beams in one loop, the widths iterating with the frame; only a width-iteration test calls it |

## `lib/engine/design/model/` — 1

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/model/model_walls.dart` | 47 | wire | the walls the project holds, as the drawing needs them; the wall plate path is on the walls branches and this reader has no caller |

## `lib/engine/design/quantities/` — 1

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/quantities/project_cost.dart` | 181 | wire | what the building costs in materials, from the bill's own quantities; the bill screen does not read it |

## `lib/engine/design/seismic/` — 1

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/seismic/seismic_note_text.dart` | 54 | wire | the one sentence about seismic actions, kept free of Flutter so a test can read it; only the DXF files (superseded) import it |

## `lib/engine/design/slab/` — 4

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/slab/slab_panel_continuity.dart` | 74 | wire | which edges a panel shares with its neighbour and what that does to its moments; the slab screen designs without it |
| `engine/design/slab/slab_project_design.dart` | 61 | wire | the slab's design off the values the input layer read; imported by slab_from_project.dart (unreachable) and one persistence test |
| `engine/design/slab/slab_self_weight.dart` | 173 | wire | the slab's own weight by the floor this building actually has; only its own test calls it |
| `engine/design/slab/slab_yield_line.dart` | 155 | wire | the yield-line condition for a panel, two clause references; no screen runs a yield-line check |

## `lib/engine/design/stair/` — 2

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/stair/stair_bars.dart` | 102 | wire | the stair's bar calls in one place, so the schedule and the drawing cannot disagree; imported only by the superseded stair DXF and a test |
| `engine/design/stair/stair_board_link.dart` | 99 | wire | the stair's takeoff for the bill of quantities; the board counts a stair without it |

## `lib/engine/design/wind/` — 2

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/design/wind/wind_gates.dart` | 369 | wire | the checks that decide whether a wind table may be used at all, six clause references, branch fix/wind-gate-codes; imported only by wind_special.dart, which is itself unreachable |
| `engine/design/wind/wind_special.dart` | 1460 | wire | the special cases of 7-6-5 to 7-6-11 (canopy, chimney, dome, fence, frame, tower, vault), 1460 lines and nineteen clause references; five tests import it and no screen does |

## `lib/engine/input/covers/` — 1

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/input/covers/stair_cover.dart` | 114 | wire | the cover a stair is designed to, decided by the cover module; only the stair view painter's test imports it |

## `lib/engine/input/project/` — 2

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/input/project/project_store.dart` | 308 | superseded | a second ProjectStore class; the live one is lib/state/project_store.dart with lib/state/project_files.dart, and two classes of the same name is the drift this register exists to stop |
| `engine/input/project/slab_from_project.dart` | 121 | superseded | reads the slab off the project; the live read goes through the input layer the slab screen uses, and this one is imported only by slab_project_design.dart (also dead) and a test |

## `lib/engine/input/project/storage/` — 3

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/input/project/storage/project_files.dart` | 36 | superseded | four file operations and a name; lib/state/project_files.dart is the live one |
| `engine/input/project/storage/project_files_io.dart` | 163 | superseded | the phone's folders for project files; the live store writes through lib/state/project_files.dart |
| `engine/input/project/storage/project_files_web.dart` | 69 | superseded | the browser's storage behind the same interface; same replacement as the io file |

## `lib/engine/input/site/` — 1

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/input/site/location_source.dart` | 46 | wire | the device's coordinate, read when the engineer asks for it; the site record that would consume it is being built now (the wind and seismic from GPS work), so this is in flight rather than abandoned |

## `lib/engine/input/tools/` — 3

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/input/tools/aggregate_iso_geometry.dart` | 149 | wire | the geometry behind the aggregate picture, kept out of the painter so a test can check it; only the aggregate painter imports it, and that painter is dead too |
| `engine/input/tools/clear_spacing.dart` | 261 | wire | clause 7-3-3-1 item ب, p.7-6: the clear gap between two bars, a check with a clause and a reason; it has no importer at all and branch fix/clear-spacing-all-elements exists for it |
| `engine/input/tools/column_reference.dart` | 427 | wire | his columns as his reference file prints them, twenty-four live rows; no screen shows the reference beside the design |

## `lib/engine/results/` — 3

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/results/pending_clauses.dart` | 123 | wire | generated by tool/gen_pending_clauses.py from tool/citations.txt: the clause numbers that are cited but not yet read on the scan; the live citation column (report/citation.dart) reads its own clause and page, so this list never reaches a page |
| `engine/results/pending_clauses_mark.dart` | 22 | wire | text with every pending clause marked, so a reader can see what is not read yet; only pending_clauses.dart imports it and branch marks-pdf holds the work |
| `engine/results/site_test.dart` | 105 | wire | a site test: what the engineer does on site, in the shape of a test; only a test imports it |

## `lib/engine/section/` — 7

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `engine/section/geometry.dart` | 415 | wire | the six integrals a plane area is, shared by every section; the section library is not wired (branch feat/tools-section), so the arithmetic reaches nothing |
| `engine/section/moment_curvature.dart` | 374 | wire | the moment-curvature curve of an RC section by strain; no screen plots or checks curvature |
| `engine/section/properties.dart` | 383 | wire | what a section comes to in the numbers a design asks for; the design engines carry their own section numbers instead |
| `engine/section/rc_section.dart` | 400 | wire | an RC section: concrete as any shape, steel as bars; branch feat/tools-section holds it and nothing live reads it |
| `engine/section/section_engine.dart` | 117 | wire | the section engine in one import; only section tests import it |
| `engine/section/shapes.dart` | 913 | wire | the shapes a structural engineer actually draws, 913 lines of areas; no screen offers a shape tool |
| `engine/section/validation.dart` | 376 | wire | what the section engine refuses and what it accepts with a warning; reachable only through the unreachable section files |

## `lib/painters/` — 6

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `painters/aggregate_iso_painter.dart` | 256 | wire | the aggregate drawn in isometric beside a cube of known volume, so the picture can be checked; only its own test draws it |
| `painters/beam_section_geometry.dart` | 118 | wire | the beam's section as marks in paper millimetres; imported by the superseded beam_report.dart and by tests |
| `painters/influence_line_painter.dart` | 278 | wire | an influence line drawn as a drawing and not a chart; only the (dead) influence sheet painter imports it |
| `painters/influence_sheet_painter.dart` | 232 | wire | the influence lines of one beam on one sheet; only its own test draws it |
| `painters/joint_detail_painter.dart` | 225 | wire | the beam-column joint as a detail; the joint screen work (deck/frame-joint) has not landed |
| `painters/slab_panel_3d_painter.dart` | 587 | wire | the panel opened out with its strips and its bottom mesh; the 3D screen draws the building, not the panel |

## `lib/plate_kernel/src/bbs/` — 6

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `plate_kernel/src/bbs/bbs_csv.dart` | 89 | wire | one line of the bar bending schedule as CSV; the chain that builds it (bbs_from_kernel -> cut_plan -> bbs_csv) stops before a screen |
| `plate_kernel/src/bbs/bbs_from_kernel.dart` | 53 | wire | the kernel's own bar rows read into the cut plan and the CSV; only its tests call it, so the schedule plate prints no cut lengths |
| `plate_kernel/src/bbs/bbs_shape_index.dart` | 74 | wire | the bar's geometry for a mark, keyed by the mark the schedule prints; no caller outside the dead bbs chain |
| `plate_kernel/src/bbs/cut_plan.dart` | 208 | wire | the bar stock the site buys, in two lengths; reachable only through the dead bbs chain |
| `plate_kernel/src/bbs/shape_sketch.dart` | 178 | wire | a bar drawn from its own geometry, legs and the turn at each joint; no screen draws a bar shape |
| `plate_kernel/src/bbs/sketch_entities.dart` | 28 | wire | the sketch as plate entities on the bar-schedule sheet; reachable only through shape_sketch.dart |

## `lib/report/` — 8

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `report/beam_report.dart` | 447 | superseded | one beam as a sheet: loads, section, bars; the live sheets are built by report/report_build.dart and the kernel's plates, and only tests import this |
| `report/footing_plan_page.dart` | 37 | superseded | the footing plan as page elements; the kernel's footing plate and general_plan.dart draw the plan now |
| `report/footing_report.dart` | 438 | superseded | the footing sheet; superseded by the live report build and the kernel's footing plate |
| `report/influence_report.dart` | 585 | superseded | the combined influence sheet for one beam; no live sheet builder calls it |
| `report/plate_page.dart` | 333 | superseded | a plate as a PDF page drawn from the DXF; the kernel exports the PDF (plate_kernel/src/export) and the plates screen saves it, so this page builder is the retired one |
| `report/sheet_pdf.dart` | 231 | superseded | one A3 landscape page per shop sheet; the kernel's exporter writes the pages the plates screen saves |
| `report/shop_sheet.dart` | 1535 | superseded | the plate as a drawing sheet: paper, frame, title block, 1535 lines; the kernel carries the sheet now (src/paper.dart, src/plate_view.dart, register.dart) and this is the retired writer |
| `report/stair_sheet.dart` | 218 | superseded | the stair's sheet from the design's own rows; the kernel's stair_plate.dart draws the stair sheet the app exports |

## `lib/widgets/` — 3

| file | lines | decision | what it holds and why it is not reached |
|---|---:|---|---|
| `widgets/frame_joint_table.dart` | 217 | wire | the joints' numbers in a table under the drawing; the joint screen it belongs to is on deck/frame-joint and has not landed |
| `widgets/seismic_card.dart` | 69 | wire | the seismic rows on a dashboard; its own header says it is not merged into the dashboard, and only its test builds it |
| `widgets/sheet.dart` | 25 | wire | an inset drawing sheet that hosts plan and elevation canvases, 25 lines; the plate screens build their own canvases, so this component has no caller |

