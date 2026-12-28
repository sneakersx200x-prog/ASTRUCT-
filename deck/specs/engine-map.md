# خريطة المحركات — كل محرك في سطر

**مبني آليًا** من الشجرة على `deck-main` عند `30c6355` بـ`/workspace/map.py` و`/workspace/mkmap.py`. الأرقام مقاسة مش مقدّرة.

## التعريفات، عشان الأرقام تتقرأ صح

- **الأعمدة**: `سطور` = سطور الملف · `تغطية` = عدد ملفات التست اللي بتستورد المحرك / عدد `test(` جواها (الملف الواحد ممكن يغطي أكتر من محرك، فالعدد ده سقف مش دقيق) · `أرقام` = عدد `expect` فيه رقم عشري وجواره مصدر مذكور (خانة شيت/وركبوك، أو بند كود + صفحة).
- **خلص (DONE)** = فيه على الأقل `expect` واحد بيربط رقم بمصدر. **مفيش محرك اتكتب «خلص» من غير ده.**
- **نصّه (HALF)** = فيه تستات، بس كلها علاقات: مفيش رقم واحد متتبَّع لمصدر.
- **لسه (NONE)** = مفيش ولا تست بيستورده.

## الحصيلة

| | محركات | |
|---|---|---|
| خلص | 68 | فيها رقم مصدره مذكور |
| نصّه | 84 | تستات علاقات بس |
| لسه | 39 | بلا أي تست |
| **الإجمالي** | **191** | |

الترتيب تحت: **الأول اللي بيطبع رقم للمهندس ومش متثبت** (ده اللي بيطلع رقم غلط)، وبعده **اللي ناقص أصلاً**، وبعده **اللي شكله خلص ومش متغطي**. والقسم الأخير اللي خلص فعلًا، للسجل.

## ١) محركات التصميم اللي بتطبع رقم ومفيش عليها ولا تست

| المحرك | سطور | تغطية | أرقام | بيعمل إيه |
|---|---|---|---|---|
| `design/frame/truss_solver.dart` | 368 | — | 0 | Plane-truss solver: direct stiffness on axial bars, then a joint-by-joint |
| `design/seismic/seismic_detailing.dart` | 331 | — | 0 | What each ductility grade asks of the detailing, item by item, and whether |
| `design/slab/slab_thickness_path.dart` | 315 | — | 0 | Slab thickness: a code path with its conditions tested, not a formula applied |
| `design/analysis/line_envelope.dart` | 295 | — | 0 | The envelope: the largest and smallest N, Q and M each section can see, over |
| `design/analysis/line_shapes.dart` | 294 | — | 0 | The shapes the screen offers out of the box. Every one of them is a |
| `design/analysis/closed_form.dart` | 287 | — | 0 | The closed-form answers the screen checks itself against, computed from the |
| `design/analysis/free_shape.dart` | 250 | — | 0 | A line the engineer draws: nodes, members between them, a support on each |
| `design/beam/beam_patterns.dart` | 239 | — | 0 | Live-load patterning for a continuous beam |
| `design/quantities/member_inventory.dart` | 162 | — | 0 | What the building has, and what the model has of it |
| `design/beam/moment_redistribution.dart` | 104 | — | 0 | Redistribution of support moments in a continuous member, ECP 203-2025 |
| `design/frame/load_train.dart` | 86 | — | 0 | عربة أحمال متحركة: أكتر من حمل بيمشي مع بعض بمسافات ثابتة |
| `design/model/model_walls.dart` | 47 | — | 0 | The walls the project holds, as the drawing needs them |

## ٢) محركات التصميم اللي عندها تستات علاقات بس — الرقم بيطلع منها ومش متثبت

| المحرك | سطور | تغطية | أرقام | بيعمل إيه |
|---|---|---|---|---|
| `design/geotech/geotech_engine.dart` | 1846 | 2f/21c | 0 | Geotechnical inputs, the foundation the soil recommends, and the pile types |
| `design/wind/wind_special.dart` | 1460 | 5f/56c | 0 | The special cases of 7-6-5 to 7-6-11, each behind its own input |
| `design/misc/frame3_for_model.dart` | 1270 | 7f/18c | 0 | The whole building as one 3D frame |
| `design/aggregate/aggregate_engine.dart` | 1264 | 3f/21c | 0 | Aggregate: the nominal maximum size, the aggregate type, and every limit the |
| `design/frame/portal_frame_engine.dart` | 1127 | 3f/35c | 0 | A standalone rigid frame: one bay, one storey, monolithic joints |
| `design/analysis/line_solver.dart` | 1064 | 1f/17c | 0 | A 2D direct-stiffness solver for a line of nodes and members: beams, |
| `design/beam/beam_design.dart` | 940 | 6f/22c | 0 | The beam design pass: the section is chosen by the app from the moments the |
| `design/loads/beam_loads.dart` | 879 | 5f/21c | 0 | The slab load a beam carries: his Beams sheet's P and Q, which live in one |
| `design/frame/frame_joint_checks.dart` | 808 | 3f/27c | 0 | 6-8-2-3-2, printed p.6-87: the column of a frame of adequate ductility, as |
| `design/frame/frame3d.dart` | 751 | 2f/5c | 0 |  |
| `design/loads/combination_engine.dart` | 654 | 2f/25c | 0 | The load combinations - ECP 203/2025, clause 3-2-1-1 branch (b), pp.3-2 to |
| `design/slab/slab_two_way.dart` | 654 | 7f/26c | 0 | Two-way solid slab: the panel is designed, not named |
| `design/slab/slab_engine.dart` | 616 | 7f/22c | 0 |  |
| `design/misc/line_frame.dart` | 582 | 1f/11c | 0 | One beam line and the columns under it, as a plane frame |
| `design/frame/beam_solver.dart` | 581 | 1f/15c | 0 | Beam solver for the internal-force screen |
| `design/column/column_seismic_detail.dart` | 539 | 1f/6c | 0 | The seismic detailing of a column, held to the frame's ductility grade |
| `design/quantities/quantity_board.dart` | 486 | 3f/19c | 0 | The bill of quantities: what the project's own designs add up to, per family |
| `design/column/circular_column.dart` | 466 | 2f/31c | 0 | The circular column: a round section, designed and checked the way the |
| `design/frame/frame_solver.dart` | 435 | 2f/30c | 0 | A 2D frame solver: direct stiffness, small displacements, pure Dart |
| `design/misc/frame_loads.dart` | 426 | 2f/19c | 0 | The frame load calculation: every load that reaches the frame, on its own |
| `design/schedule/schedule_engine.dart` | 382 | 3f/23c | 0 | The bar schedule: what a steel fixer needs, one row per member, built from the |
| `design/wind/wind_gates.dart` | 369 | 2f/23c | 0 | The checks that decide whether a table may be used at all, and the ones that |
| `design/beam/continuous_beam.dart` | 339 | 7f/24c | 0 | Continuous beam analysis, from the beam's own spans and loads |
| `design/foundation/footing_seismic.dart` | 281 | 3f/29c | 0 | The two equilibrium checks of the seismic chapter, at the footing |
| `design/slab/slab_schedule.dart` | 281 | 1f/4c | 0 | The bar schedule for one panel: the table his own workbook carries on the |
| `design/punching/punching_engine.dart` | 280 | 1f/8c | 0 | Punching shear, ported cell by cell from his Inputs sheet, rows 270 to 295: |
| `design/slab/slab_load_distribution.dart` | 277 | 1f/1c | 0 | His Beams sheet's reduction of a slab panel's load onto the beams that edge |
| `design/frame/joint_design.dart` | 270 | 1f/7c | 0 | One beam-column joint, designed: the shear, the confinement, the anchorage |
| `design/seismic/seismic_gates.dart` | 268 | 3f/9c | 0 | Every question the seismic run can stop on, in the order it asks them |
| `design/walls/wall_clauses.dart` | 227 | 1f/4c | 0 | The two wall clauses whose answer is a state and not a number: 6-8-3-6 and |
| `design/quantities/concrete_rows.dart` | 225 | 1f/0c | 0 | The concrete, member by member: every number in the bill's concrete section |
| `design/frame/load_cases.dart` | 219 | 2f/10c | 0 | Load cases and the design envelope: the worst and the least of every |
| `design/column/column_checks.dart` | 212 | 6f/15c | 0 | A column group's checks, ported from the old app's verification tab |
| `design/frame/seismic_frame_geometry.dart` | 205 | 1f/4c | 0 | cl 6-8-2-1, printed p.6-81 (PDF 272): the two geometry conditions every |
| `design/frame/frame_envelope.dart` | 187 | 1f/5c | 0 | The envelope of a frame: the largest and smallest end force each member sees |
| `design/quantities/project_cost.dart` | 181 | 1f/13c | 0 | What the building costs in materials: the quantities the bill prints, the |
| `design/foundation/fence_pad_engine.dart` | 175 | 1f/9c | 0 | A fence post's pad: the soil pressure under it, and the plain-concrete layer |
| `design/slab/slab_self_weight.dart` | 173 | 1f/8c | 0 | The slab's own weight, by the floor this building actually has |
| `design/slab/slab_panels_for_model.dart` | 165 | 1f/3c | 0 | The slabs of a building, designed panel by panel, so the bill can count their |
| `design/foundation/footing_from_columns.dart` | 151 | 2f/5c | 0 | The footings start from the columns the app designed, not from a typed list |
| `design/beam/beam_crack.dart` | 150 | 2f/16c | 0 | The beam's crack width, on the section the ultimate design chose |
| `design/beam/section_properties.dart` | 149 | 2f/11c | 0 | The properties of a T or an L section: area, centroid and second moment |
| `design/model/footings_for_3d.dart` | 148 | 1f/0c | 0 | The pads the 3D draws, from the soil numbers the project holds |
| `design/quantities/project_materials.dart` | 143 | 2f/19c | 0 | The material bill for one project: the takeoff's inputs, assembled from the |
| `design/model/model_footings.dart` | 140 | 4f/42c | 0 | The footings the model carries, from the footings the app designed |
| `design/torsion/torsion_input.dart` | 138 | 1f/4c | 0 | Where a line's torsion comes from, and how it is stored |
| `design/frame/member_graph.dart` | 134 | 1f/5c | 0 | The member graph: which columns a drawn member actually reaches |
| `design/foundation/bearing_engine.dart` | 109 | 2f/17c | 0 | The bearing check of 4-2-4, read off ص.4-49 |
| `design/stair/stair_bars.dart` | 102 | 2f/12c | 0 | The stair's bar calls, in one place |
| `design/loads/cases_for_line.dart` | 93 | 1f/4c | 0 | The cases one line is designed on, split out of the load it carries today |
| `design/walls/wall_interaction.dart` | 89 | 1f/4c | 0 | A wall's interaction diagram, on the column section model the code sends it to |
| `design/model/model_from_project.dart` | 88 | 1f/0c | 0 | The building the 3D reads, from the project the man has open |
| `design/frame/load_path.dart` | 80 | 1f/6c | 0 | مسار حمل الوحدة: الخط اللي بيمشي عليه الحمل في خط التأثير |
| `design/column/columns_config_of.dart` | 79 | 2f/4c | 0 | The building's column config, in one place |
| `design/slab/slab_panel_continuity.dart` | 74 | 1f/7c | 0 | Which of a panel's edges another panel shares, and what that gives each |
| `design/frame/truss_model.dart` | 64 | 1f/6c | 0 | Plane trusses for the internal-force screen |
| `design/foundation/pile_cap_checks.dart` | 54 | 1f/8c | 0 | A cap row as a Check: the engine's numbers, the spec's identity |
| `design/seismic/seismic_note_text.dart` | 54 | 1f/4c | 0 | The one sentence about seismic actions, in a file with no Flutter import so |
| `design/slab/slab_project_design.dart` | 50 | 1f/2c | 0 | The slab's design, off the values the input layer read |

## ٣) الباقي اللي مالهوش تست خالص (مدخلات، جداول، نماذج، نتائج)

| المحرك | سطور | تغطية | أرقام | بيعمل إيه |
|---|---|---|---|---|
| `input/tools/column_reference.dart` | 427 | — | 0 | His columns, as his reference file prints them |
| `section/validation.dart` | 376 | — | 0 | What the engine refuses, and what it accepts with a warning |
| `input/tools/stirrup_detail.dart` | 322 | — | 0 | The column tie, as a detail: its shape, its net dimensions, its cover, its |
| `input/tools/eval_value.dart` | 267 | — | 0 | The workbook's value model |
| `input/tools/clear_spacing.dart` | 261 | — | 0 | Clause 7-3-3-1 item ب, printed p.7-6: the clear gap between two single bars |
| `input/tools/flange_width.dart` | 232 | — | 0 | The effective flange width of a T or L beam, as his workbook builds it |
| `input/project/plan_topology.dart` | 208 | — | 0 | What a set of drawn lines makes: closed loops, and the places it does not |
| `input/tools/eq_node.dart` | 169 | — | 0 | One equation, as parts, before anything draws it |
| `input/project/storage/project_files_io.dart` | 163 | — | 0 | The phone's own folders: documents, then support, then temporary |
| `input/tools/ld_code.dart` | 145 | — | 0 | The code's development length, ported from his own engine block at Inputs |
| `input/tools/seismic_zones.dart` | 137 | — | 0 | The seismic zone of every city ECP 201 (2012) lists, table (8-2-b) p.119, |
| `results/pending_clauses.dart` | 101 | — | 0 | Generated by tool/gen_pending_clauses.py from tool/citations.txt |
| `input/tools/eval_graph.dart` | 98 | — | 0 | The workbook as the app holds it: one line per cell, streamed in |
| `input/tools/number_input.dart` | 88 | — | 0 | Numbers as he types them |
| `results/punch_state.dart` | 87 | — | 0 | The state a punching verdict is in, as a value |
| `input/tools/slab_two_way_tables.dart` | 86 | — | 0 | GENERATED from the workbook: جداول Tables rows 179..250, the two-way plate |
| `results/slab_thickness_verdict.dart` | 85 | — | 0 | One place decides whether a slab is thick enough |
| `input/project/climate_project.dart` | 84 | — | 0 | The place record the project holds |
| `input/tools/ld_rule.dart` | 81 | — | 0 | His anchorage ladder, ported cell by cell from the bar-bending sheet: Ld in |
| `input/project/storage/project_files_web.dart` | 69 | — | 0 | The browser's own storage, behind the same interface as the phone's folders |
| `input/tools/concrete_modulus.dart` | 50 | — | 0 | The concrete's modulus of elasticity, from the code rather than from a form |
| `input/project/combined_footing_project.dart` | 47 | — | 0 | The combined footing the app designs, held by the app |
| `input/tools/ec_modulus.dart` | 42 | — | 0 | The concrete modulus, in one place, with the clause behind it |
| `input/project/storage/project_files.dart` | 36 | — | 0 |  |
| `input/tools/column_sections.dart` | 35 | — | 0 | The key a column's section is stored under, in one place |
| `input/tools/drawing_units.dart` | 24 | — | 0 | One number, one spelling |
| `results/pending_clauses_mark.dart` | 21 | — | 0 | [text] with every pending clause number marked, and the numbers that were |

## ٤) الباقي اللي عنده علاقات بس

| المحرك | سطور | تغطية | أرقام | بيعمل إيه |
|---|---|---|---|---|
| `section/shapes.dart` | 913 | 3f/36c | 0 | The shapes a structural engineer actually draws, each one an area with six |
| `input/tools/development_length.dart` | 533 | 2f/9c | 0 | Development length, laps and the bar-surface minimums, from the 2025 print |
| `input/project/site_geometry.dart` | 528 | 2f/11c | 0 | The site, as the one model both the building and the layout read |
| `input/loads/live_load_table.dart` | 480 | 2f/9c | 0 | Table (4-1) of ECP 201/2011, "الأحمال الحية للمباني المختلفة" - imposed loads |
| `section/geometry.dart` | 415 | 2f/31c | 0 | The arithmetic every section shares: the six integrals a plane area is made |
| `section/rc_section.dart` | 400 | 2f/28c | 0 | A reinforced-concrete section: the concrete as any shape, the steel as layers |
| `section/properties.dart` | 383 | 2f/22c | 0 | What a section comes to, in the numbers a design asks for and in the units |
| `section/moment_curvature.dart` | 374 | 1f/14c | 0 | The moment-curvature curve of a reinforced-concrete section, by strain |
| `input/project/project_store.dart` | 336 | 1f/3c | 0 | The projects on the phone: what is there, what one is called, and how one is |
| `results/seismic_base_shear.dart` | 253 | 4f/37c | 0 | The base shear, from the project to a number the frame can use |
| `input/materials/material_inputs.dart` | 244 | 3f/19c | 0 | The material inputs a project carries, read from the project and named when |
| `input/project/element_fields.dart` | 194 | 1f/14c | 0 | The inputs an element adds for a check that cannot run without them |
| `input/loads/load_model.dart` | 166 | 3f/10c | 0 | The one load model of the project, derived from the loads he entered |
| `input/tools/outcome.dart` | 163 | 2f/9c | 0 | What an engine answers when it can either design something or refuse |
| `input/project/wind_project.dart` | 160 | 1f/13c | 0 | The wind inputs the project holds |
| `input/project/case_contract.dart` | 155 | 1f/21c | 0 | The load-case contract: the shape every module's output takes before it can |
| `input/tools/aggregate_iso_geometry.dart` | 149 | 1f/5c | 0 | The geometry behind the aggregate picture, kept out of the painter so it can |
| `results/lateral_cases.dart` | 135 | 4f/13c | 0 | The project's seismic run, as the lateral cases a frame and a footing take |
| `input/tools/spacing_requirement.dart` | 130 | 1f/4c | 0 | The gap a bar has to keep, from the code's own rule |
| `section/section_engine.dart` | 117 | 3f/39c | 0 | The section engine, in one import: what a plane area comes to |
| `input/project/slab_from_project.dart` | 107 | 1f/2c | 0 | The slab, read off the project |
| `results/site_test.dart` | 105 | 1f/14c | 0 | A site test: what the engineer does on site, kept in the same shape as a |
| `results/footing_seismic.dart` | 100 | 4f/27c | 0 | The seismic numbers a footing set needs, from the project's own run |
| `results/check_text.dart` | 89 | 3f/28c | 0 | What one check prints, taken off the model rather than rebuilt by a screen |
| `input/tools/bar_spacing.dart` | 51 | 3f/21c | 0 | One bar's area and the spacing that carries a design area, in one place |

## ٥) اللي خلص فعلًا — رقم بمصدره

| المحرك | سطور | تغطية | أرقام | بيعمل إيه |
|---|---|---|---|---|
| `results/check.dart` | 242 | 25f/213c | 45 | One check, in the one shape every screen reads |
| `results/source_ref.dart` | 387 | 11f/109c | 37 | Where a number on a screen came from, in one type |
| `design/stair/stair_engine.dart` | 766 | 34f/192c | 29 | A stair flight, designed the way his own Stairs sheet designs it |
| `design/misc/water_section_engine.dart` | 321 | 3f/19c | 22 | The water-retaining section check of 4-3-2-7, read off ص.4-73..4-75 |
| `design/wind/wind_engine.dart` | 911 | 3f/18c | 20 | Wind loading on a building, from ECP 201 chapter 7, in the app |
| `input/project/wind_inputs.dart` | 264 | 3f/24c | 20 | What a wind design is given |
| `input/tools/wind_tables.dart` | 1286 | 8f/80c | 20 | The printed tables of ECP 201 chapter 7, as lookups, and nothing else |
| `design/beam/beam_engine.dart` | 1515 | 6f/85c | 19 | Transcribed: AN8 d = t - cov_b - d_bs - d_bb/2; |
| `design/column/column_engine.dart` | 2400 | 35f/167c | 19 | Column design, reproducing the Columns sheet of build311 |
| `design/column/effective_length.dart` | 302 | 33f/185c | 19 | ECP 203-2025, cl 6-4-5-1, printed p.6-45: the effective length H0 of a |
| `design/quantities/mix_design.dart` | 182 | 3f/11c | 18 | Concrete mix design by absolute volume, ported from the workbook's |
| `design/slab/slab_deflection.dart` | 457 | 1f/7c | 18 | Slab deflection: the check that stands in when the thickness exemption does |
| `input/materials/mix_inputs.dart` | 272 | 6f/30c | 18 | The concrete mix's own input block, as values |
| `input/project/project.dart` | 247 | 94f/384c | 17 | One project: the numbers he typed, the workbook it was edited against, and |
| `design/frame/joint_shear.dart` | 422 | 1f/6c | 15 | فحص وصلة الكمرة بالعمود المونوليث (الكود المصري، الباب ٦، بند ٦-٦) |
| `design/stair/stair_detailing.dart` | 3136 | 29f/168c | 15 | The steel a stair flight is actually built with, and the checks that say it |
| `design/stair/stair_space.dart` | 940 | 31f/181c | 15 | The stair as the space allows it, before any steel is designed |
| `design/strut_and_tie/strut_and_tie_engine.dart` | 400 | 1f/23c | 13 | Strut-and-tie capacity, read off the printed ECP 203-2025 chapter 6-11 |
| `design/foundation/footing_engine.dart` | 2346 | 26f/158c | 11 | Isolated footings, reproducing the Footings sheet of build311 |
| `design/beam/beam_deflection.dart` | 228 | 1f/13c | 10 | One span of a beam, through the deflection chain the deck already holds |
| `design/beam/panelled_beams.dart` | 1049 | 1f/49c | 10 | Panelled beams (الكمرات المتقاطعة): a grid of beams in two directions, no |
| `design/beam/panelled_math.dart` | 156 | 2f/50c | 10 | The arithmetic the panelled-beam module stands on, kept in one file with no |
| `design/model/building_model.dart` | 1282 | 42f/206c | 10 | The project model: the one place the geometry and the loads live, so every |
| `design/quantities/material_takeoff.dart` | 199 | 1f/5c | 10 | The bill's material lines: what a cubic metre of concrete and of brickwork |
| `design/quantities/wall_quantities.dart` | 161 | 1f/5c | 10 | The wall, plaster and floor areas the bill multiplies, built from geometry the |
| `design/torsion/torsion_engine.dart` | 1248 | 2f/9c | 10 | Torsion in a reinforced-concrete section: the stress it puts on the |
| `input/materials/material_tables.dart` | 237 | 5f/29c | 10 | The workbook's own material tables: the mortar mixes and the brick types the |
| `design/foundation/tie_beam_engine.dart` | 562 | 1f/16c | 9 | The tie beams: the member that ties one footing to the next |
| `design/quantities/concrete_quantities.dart` | 403 | 4f/48c | 9 | The concrete a building takes: one figure per element, and one place that |
| `input/project/project_inputs.dart` | 270 | 31f/162c | 9 | What a model reads from the project, handed to it rather than reached for |
| `design/beam/doubly_reinforced.dart` | 392 | 1f/14c | 8 | The doubly reinforced rectangular section, cl 4-2-1-2-4-د, printed p.4-8 |
| `design/walls/wall_engine.dart` | 1657 | 12f/69c | 8 | Walls, as his workbook designs them |
| `input/tools/k_limits.dart` | 142 | 2f/26c | 8 | The flexure limit K_lim, derived from the steel grade rather than frozen |
| `design/beam/corbel_engine.dart` | 337 | 1f/18c | 7 | A corbel: the short cantilever of 4-2-2-5, ص.4-33..4-35 |
| `design/beam/deep_beam_engine.dart` | 267 | 1f/23c | 7 | A deep beam: the shear of 4-2-2-7-1, ص.4-40..4-42 |
| `input/tools/concrete_strength.dart` | 11 | 1f/3c | 7 | The concrete's tensile strength, as one function with its clause |
| `design/beam/beam_interaction.dart` | 240 | 1f/6c | 5 | The beam's two charts, from the beam engine's own arithmetic |
| `design/stair/stair_drawings.dart` | 2426 | 8f/48c | 5 | The four views of the stair, built as geometry in millimetres |
| `design/walls/walls_engine.dart` | 1769 | 3f/23c | 5 | Walls design engine — ECP 203/2025, the wall chapter (6-5) with the column |
| `design/foundation/combined_footing_engine.dart` | 582 | 8f/44c | 4 | The combined footing of two columns, and the strap beam when he asks for one |
| `design/foundation/combined_footing_rigidity.dart` | 162 | 1f/16c | 4 | Rigid or flexible: the test of 6-7-3-2, read off ص.6-74 |
| `design/frame/beam_model.dart` | 192 | 7f/41c | 4 | Beams for the internal-force (N, Q, M) screen and its influence lines |
| `design/frame/influence_line.dart` | 189 | 4f/16c | 4 | Influence lines for a beam: one unit load travelling along the span, and |
| `design/misc/column_interaction.dart` | 853 | 1f/7c | 4 | The column's own M–N interaction diagram |
| `design/schedule/bar_schedules.dart` | 1947 | 13f/58c | 4 | One bar schedule per element, every one of them built from the numbers the |
| `design/slab/slab_top_mesh.dart` | 91 | 1f/4c | 4 | بند ٩، ص.٦-٧، من 6-2-1-2-3 «التسليح»: |
| `input/project/combined_footing_input.dart` | 161 | 2f/18c | 4 | What a combined footing is designed from |
| `design/column/column_biaxial_check.dart` | 206 | 1f/5c | 3 | The strain-compatibility cross-check of the column section, transcribed from |
| `design/layout/layout_engine.dart` | 2245 | 2f/60c | 3 | Site layout: an empty plot in, a suggested column grid out |
| `design/loads/loads_engine.dart` | 235 | 3f/15c | 2 | The areal load chain, rebuilt in the app from the inputs his workbook takes, |
| `design/slab/flat_slab.dart` | 1367 | 1f/18c | 2 | The flat slab: a plate on columns with no beams, clause 6-2-5, printed p.6-16 |
| `design/slab/ribbed_slab.dart` | 1422 | 1f/17c | 2 | Ribbed and hollow-block slabs (الهوردي) and waffle slabs: the dimensional |
| `design/stair/stair_deflection.dart` | 311 | 2f/12c | 2 | The deemed-to-satisfy route for a flight's deflection, and what it is not |
| `design/stair/stair_shear.dart` | 277 | 1f/7c | 2 | Shear in a stair flight, and the fact that the code has no clause for it |
| `design/walls/wall_bars.dart` | 408 | 1f/14c | 2 | A wall's distributed steel as bars: one diameter and one spacing, per face |
| `input/loads/loads_inputs.dart` | 92 | 3f/15c | 2 | What the areal load chain is given, and the code's own load factors |
| `input/tools/bar_schedule.dart` | 742 | 6f/37c | 2 | Reinforcement as real bars: a mark, a diameter, a shape, a cut length, a |
| `input/tools/slab_ribbed_two_way_tables.dart` | 144 | 1f/17c | 2 | The two α/β tables for two-way ribbed slabs, transcribed from the code |
| `design/foundation/pile_cap_engine.dart` | 1555 | 19f/80c | 1 | Pile cap design, ported from his `كاب خوازيق Pile Cap` sheet, block by |
| `design/seismic/seismic_engine.dart` | 2006 | 14f/90c | 1 | Seismic actions - ECP 201 (2012), chapter 8, from the zone to the base shear, |
| `input/covers/cover_inputs.dart` | 687 | 5f/35c | 1 | Concrete cover, one value per element family, the fire check each one |
| `input/covers/stair_cover.dart` | 114 | 1f/9c | 1 | The cover a stair is designed to, decided by the cover module and not by a |
| `input/project/seismic_inputs.dart` | 241 | 16f/89c | 1 | What a seismic design is given |
| `input/project/seismic_project.dart` | 242 | 10f/54c | 1 | The seismic inputs the project holds |
| `input/text/language.dart` | 30 | 49f/166c | 1 | The language the app is showing, as an input |
| `input/tools/crack_width.dart` | 322 | 4f/21c | 1 | Crack width, ECP 203-2025 cl. 4-3-2 «حالات حدود التشخير» (p.4-66 to p.4-70) |
| `input/tools/foundation_steel.dart` | 84 | 1f/10c | 1 | What cl 6-7-1 puts under a foundation's steel and its depth, by name |
| `results/seismic_rows.dart` | 292 | 3f/10c | 1 | The seismic result as rows: the data, with no widget in it |
