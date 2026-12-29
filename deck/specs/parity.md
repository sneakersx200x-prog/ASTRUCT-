# خريطة التغطية — parity

خمسة وأربعين محركاً، كل واحد بتصنيفه وباللي بيقف عليه، وبمساره في `deck`.

**أساس التصنيف:** قراءة الملف نفسه في الشجرة القديمة (`fix/crack-on-be2`). التصنيف:
- **code** — بيستشهد ببنود ومعادلات وصفحات، ومايقراش خانة شيت؛
- **mixed** — الاتنين: استشهادات وخلايا شيت أو جدول منسوخ؛
- **copy** — خلايا شيت بلا استشهاد، أو صف منسوخ واقف مكان قاعدة؛
- **thin** — عنصر واحد واستشهاداته ماتغطيش اللي بيحسبه؛
- **calc** — حساب بلا استشهاد كود في أي اتجاه (تحليل، تكرار، هندسة).

**عمود `deck`:** اتحقق بمساواة اسم الملف في `deck/lib`، والستة اللي مالقوش توأم بالاسم اتربطوا بالكود اللي بيعمل نفس الشغل (moment_redistribution · portal_frame_engine · ribbed_slab). والـ**—** معناه إن الشغل ده **مش موجود في deck** لحد دلوقتي، وده فرق حقيقي بين الشجرتين مش خطأ في الجدول.

| الملف القديم | التاب | النوع | اللي بيقف عليه | deck |
|---|---|---|---|---|
| lib/walls_engine.dart | `Walls` | **code** | cl. 6-8-3 and ch.6 wall clauses, 105 citations, no sheet cell | `deck/lib/engine/design/walls/walls_engine.dart` | موصول من lib |
| lib/wall_engine.dart | `Wall (single)` | **code** | cl. 4-2-5, 6-2-1-2-1, 6-8-3 - 46 citations, no sheet cell | `deck/lib/engine/design/walls/wall_engine.dart` | موصول من lib |
| lib/crack_width.dart | `Crack width` | **code** | cl. 4-3-2-2, p.4-66, Tables 4-11/4-12, Eqs [4-83]-[4-86] - 29 citations, no sheet cell | `deck/lib/engine/input/tools/crack_width.dart` | موصول من lib |
| lib/slab_deflection.dart | `Slab/beam deflection` | **code** | Eqs 4-70, [4-73], [4-74]-[4-79], pp.4-61..4-64 - 38 citations, no sheet cell | `deck/lib/engine/design/slab/slab_deflection.dart` | موصول من lib |
| lib/slab_thickness_path.dart | `Slab thickness route` | **code** | cl. 4-3-1-3-2 p.4-66 and 6-2-1-3-2 p.6-7 - 22 citations | `deck/lib/engine/design/slab/slab_thickness_path.dart` | موصول من lib |
| lib/circular_column.dart | `Circular column` | **code** | `deck/lib/engine/design/column/circular_column.dart` | موصول من lib | مش موجود|
| lib/flat_slab.dart | `Flat slab` | **code** | `deck/lib/engine/design/slab/flat_slab.dart` | موصول من lib | مش موجود|
| lib/punching_engine.dart | `Punching` | **code** | cl. 4-2-4 and 6-2-5, 11 citations | `deck/lib/engine/design/punching/punching_engine.dart` | موصول من lib |
| lib/pile_cap_engine.dart | `Pile cap` | **code** | strut-and-tie and cl. 4-2, 21 citations | `deck/lib/engine/design/foundation/pile_cap_engine.dart` | موصول من lib |
| lib/portal_frame_engine.dart | `Portal frame` | **code** | cl. 6-3, 6-8 - 16 citations | `deck/lib/engine/design/frame/portal_frame_engine.dart` | موصول من lib |
| lib/panelled_beams.dart | `Panelled beams` | **code** | cl. 6-3 and 4-2 - 43 citations | `deck/lib/engine/design/beam/panelled_beams.dart` | من test/bin بس |
| lib/wind_engine.dart | `Wind` | **code** | ch. 7, Eq 7-5 p.7-89 and the pressure coefficients - 19 citations | `deck/lib/engine/design/wind/wind_engine.dart` | موصول من lib |
| lib/seismic_engine.dart | `Seismic` | **code** | cl. 6-8 and the base-shear route - 24 citations | `deck/lib/engine/design/seismic/seismic_engine.dart` | موصول من lib |
| lib/aggregate_engine.dart | `Aggregate / takeoff` | **code** | quantities with 20 clause citations; no design decision | `deck/lib/engine/design/aggregate/aggregate_engine.dart` | موصول من lib |
| lib/beam_deflection.dart | `Beam deflection` | **code** | `deck/lib/engine/design/beam/beam_deflection.dart` | من test/bin بس | مش موجود|
| lib/ribbed_span_moments.dart | `Ribbed moments` | **code** | cl. 6-2-3, 22 citations | `deck/lib/engine/design/slab/ribbed_slab.dart` | موصول من lib |
| lib/ribbed_solid_part.dart | `Ribbed solid part` | **code** | cl. 6-2-3 tables, 7 citations | `deck/lib/engine/design/slab/ribbed_slab.dart` | موصول من lib |
| lib/ribbed_cantilever.dart | `Ribbed cantilever` | **code** | cl. 6-2-3, 9 citations | `deck/lib/engine/design/slab/ribbed_slab.dart` | موصول من lib |
| lib/beam_engine.dart | `Beam (single section)` | **mixed** | 132 clause citations AND sheet cells (3 Beams!/Tables! reads) and a transcribed strain-check table | `deck/lib/engine/design/beam/beam_engine.dart` | موصول من lib |
| lib/column_engine.dart | `Columns` | **mixed** | 28 citations AND 30 sheet cells: workbookDesign() is a transcription with values that went stale, and the strain cross-check is a 24-row constant | `deck/lib/engine/design/column/column_engine.dart` | موصول من lib |
| lib/footing_engine.dart | `Footings` | **mixed** | 49 citations AND 9 sheet cells plus sampleFootings() as transcribed data | `deck/lib/engine/design/foundation/footing_engine.dart` | موصول من lib |
| lib/torsion_engine.dart | `Torsion` | **mixed** | 44 citations (4-57..4-63) AND 8 sheet cells and 33 transcription mentions | `deck/lib/engine/design/torsion/torsion_engine.dart` | موصول من lib |
| lib/beam_loads.dart | `Beam loads` | **mixed** | the panel chain is his (Slabs!X..AF) and the factors are the code's | `deck/lib/engine/design/loads/beam_loads.dart` | موصول من lib |
| lib/slab_engine.dart | `One-way slab` | **mixed** | 11 citations and 8 sheet cells (his row-by-row transcription) | `deck/lib/engine/design/slab/slab_engine.dart` | موصول من lib |
| lib/slab_two_way.dart | `Two-way slab` | **mixed** | 17 citations and 6 sheet cells (Tables rows 179..250, sl_kpos 1.25, sl_red 0.75) | `deck/lib/engine/design/slab/slab_two_way.dart` | موصول من lib |
| lib/slab_two_way_tables.dart | `Two-way coefficient table` | **mixed** | the coefficient table, transcribed, with its own source marked REVIEW | `deck/lib/engine/input/tools/slab_two_way_tables.dart` | موصول من lib |
| lib/slab_ribbed_two_way_tables.dart | `Ribbed two-way tables` | **mixed** | 5 citations and 3 sheet cells | `deck/lib/engine/input/tools/slab_ribbed_two_way_tables.dart` | موصول من lib |
| lib/layout_engine.dart | `Layout / slab geometry` | **mixed** | 48 citations and 2 sheet cells (Table 4-10 route) | `deck/lib/engine/design/layout/layout_engine.dart` | موصول من lib |
| lib/schedule_engine.dart | `Bar schedule` | **mixed** | 8 citations and 7 sheet-cell mentions | `deck/lib/engine/design/schedule/schedule_engine.dart` | موصول من lib |
| lib/stair_detailing.dart | `Stair detailing` | **mixed** | 16 citations and 3 transcription mentions | `deck/lib/engine/design/stair/stair_detailing.dart` | موصول من lib |
| lib/stair_engine.dart | `Stair` | **thin** | 1 clause citation for a whole element: the geometry and the moments are not cited | `deck/lib/engine/design/stair/stair_engine.dart` | موصول من lib |
| lib/combined_footing_engine.dart | `Combined footing` | **thin** | 7 citations, and no service-load input at all | `deck/lib/engine/design/foundation/combined_footing_engine.dart` | موصول من lib |
| lib/loads_engine.dart | `Loads` | **copy** | 12 sheet cells and 0 clause citations: the load composition is his | `deck/lib/engine/design/loads/loads_engine.dart` | موصول من lib |
| lib/slab_load_distribution.dart | `Slab load distribution` | **copy** | 19 sheet cells and 0 clause citations | `deck/lib/engine/design/slab/slab_load_distribution.dart` | موصول من lib |
| lib/influence/development_length.dart | `Development length (influence)` | **copy** | one transcribed row (fcu 30, fy 400, phi 16 -> 800 mm) that refuses every other combination | `deck/lib/engine/input/tools/development_length.dart` | موصول من lib |
| lib/geotech_engine.dart | `Geotech` | **calc** | no clause and no sheet: a calculation with no code citation | `deck/lib/engine/design/geotech/geotech_engine.dart` | موصول من lib |
| lib/portal_frame_influence.dart | `Portal frame influence` | **calc** | no clause and no sheet | `deck/lib/engine/design/frame/portal_frame_engine.dart` | موصول من lib |
| lib/portal_frame_steel.dart | `Portal frame steel` | **calc** | no clause and no sheet | `deck/lib/engine/design/frame/portal_frame_engine.dart` | موصول من lib |
| lib/analysis/line_solver.dart | `Line solver` | **calc** | structural analysis, not a code check | `deck/lib/engine/design/analysis/line_solver.dart` | موصول من lib |
| lib/beam_patterns.dart | `Beam patterns` | **calc** | pattern envelopes, no clause | `deck/lib/engine/design/beam/beam_patterns.dart` | موصول من lib |
| lib/beam_redistribution.dart | `Beam redistribution` | **calc** | redistribution arithmetic, cited in beam_design | `deck/lib/engine/design/beam/moment_redistribution.dart` | موصول من lib |
| lib/column_convergence.dart | `Column convergence` | **calc** | iteration, no clause | — | مش موجود |
| lib/column_biaxial_check.dart | `Biaxial cross-check` | **calc** | a cross-check, no clause | `deck/lib/engine/design/column/column_biaxial_check.dart` | موصول من lib |
| lib/slab_self_weight.dart | `Slab self weight` | **calc** | self weight, no clause | — | مش موجود |
| lib/stair_bars.dart | `Stair bars` | **calc** | bar layout, no clause | `deck/lib/engine/design/stair/stair_bars.dart` | موصول من lib |
## اللي مش موجود في deck

`circular_column` · `flat_slab` · `beam_deflection` · `column_convergence` · `slab_self_weight`.

الأربعة الأولى كانت في الشجرة القديمة بمحركات كاملة؛ نقلها قرار، مش سهو. و`beam_deflection` بالذات هو اللي فيه الثقب المسجّل في `specs/i-tsec.md` (`I_g` = مستطيل الجذع مهما كانت الشفة).
