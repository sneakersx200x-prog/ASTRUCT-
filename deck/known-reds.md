# Known reds — measured on `0d7f21258`

Run `53233784791`, artifact `suite-evidence` (`suite.json` + `suite.log`).
**136 rows: 135 in the list, 1 golden below. The suite counts the golden as a
failure, so the gate counts its row too.**

Every row is `file:line` — the test's own name — the reason it fails.
The line is the failing frame from the stack in the log, not the test's
declaration line, so it points at the `expect` that threw.

The census is this file's head. `f06b55818` measured 143 and its seven extra were
seven plan-editor screen tests, fixed in the commit before this one; none of them
is on this list, and no row here changed for them. The count below is the count
in `tool/suite_ceiling.txt`, and the gate reads both.

This replaces the 25-name list checked at `6e08dca79` and `cc9103fa8` on 30
December. That list was a census on `032ab8ff0` (593 test files, 3,547 rows),
and its prose is still in git history at those commits. Nothing from it is
carried over here by hand: every row below is a block in one run's log.

This is the work record: which red, in which file, at which line, and why it
fails. The gate reads one thing from it — the number of rows below, the list and
the golden together — and fails the run when that number is not the number in
`tool/suite_ceiling.txt`. Two files holding the count of the same thing is how
this project ended up with a ceiling of 186 over a suite with 136 reds: a number
in a file nothing reads is not a guard.

What the gate holds, in two places and one direction:
1. `tool/suite_ceiling.txt` is the suite's failure count. More failures than the
   ceiling fails the run. Fewer is not an error and is printed, so the next
   commit can lower the file to it.
2. The rows here must add up to that ceiling. A file that disagrees with the
   ceiling is a list that has stopped describing the suite, and it fails the run
   instead of being read as permission.
3. A commit that fixes a red lowers the ceiling and deletes the row in the same
   commit. The number only goes down; a red that is not written down here is a
   red nobody is working on, even when the counts agree.

## The list


### `test/data/code_register_test.dart`

- `:78` — a row carries an address, a page and a state
  Expected: a value less than <25> / Actual: <38> / Which: is not a value less than <25>

### `test/engine/arabic_note_asks_the_dictionary_test.dart`

- `:41` — the notes that print on an Arabic screen are asked of the dictionary
  Expected: non-empty / Actual: '' / face_positive_of_negative has a note to say

### `test/engine/beam_item_b_face_and_span_test.dart`

- `:59` — a ductile-frame beam carries both rows of item (ب)
  Expected: contains 'no curtailment is drawn' / Actual: '' / Which: does not contain 'no curtailment is drawn'

### `test/engine/check_section_test.dart`

- `:77` — the engine designs a section that passes every row it prints
  Expected: <168> / Actual: <192> / 24 active groups at seven rows each
- `:237` — a 300 square the engineer drew is refused, row by row
  Expected: <188> / Actual: <212>

### `test/engine/checks_for_model_test.dart`

- `:356` — no Arabic row prints a clause number outside an isolate
  Expected: false / Actual: <true> / كمرة ⁦X1⁩ / Positive capacity at the face, as a fraction of the negative: a reference in the Arabic row is not isolated, so it prints in the paragraph's direction: "البند 6-8-2-3-1 مكتو

### `test/engine/clause_promises_test.dart`

- `:48` — every clause-citing note is tracked, and the set is generated
  Expected: empty / Actual: Set:[ / '0c7a18b8fd87',
- `:76` — every promise is verified, owned, or counted as bare
  Expected: empty / Actual: Set:['21698b905ab2'] / a test asserts a note the inventory does not hold: the sentence behind it was edited until the scanner lost it
- `:105` — the debt is counted, not hidden
  Expected: <408> / Actual: <409>

### `test/engine/clause_register_guard_test.dart`

- `:215` — every clause the code cites is registered, read, or on the drift list
  Expected: empty / Actual: [ / '4-2-1-2-3',
- `:306` — an address appears twice only when the two rows agree
  Expected: empty / Actual: ['6-8-2-2: page ص.6-82 against ص.؟']

### `test/engine/column_checks_flip_test.dart`

- `:225` — the column rows carry the numbers the column engine decided
  Expected: non-empty / Actual: [] / every column group is on the list, checked or not

### `test/engine/column_checks_test.dart`

- `:62` — a group carries the six rows the old tab carried, in its order
  Expected: [ / 'axial', / 'bending_x',
- `:86` — every row cites the clause and the page the print gives it
  Bad state: No element / dart:collection                            ListBase.firstWhere / test/engine/column_checks_test.dart 86:51  main.<fn>
- `:186` — the rows print as Checks with their Arabic names and their state
  Expected: 'Longitudinal steel, minimum' / Actual: 'Longitudinal steel against the minimum' / Which: is different.

### `test/engine/column_convergence_test.dart`

- `:162` — the reference building settles, and the passes are counted
  Expected: true / Actual: <false>

### `test/engine/column_joint_alpha_test.dart`

- `:89` — the row names the source, the ratio and the length it produced
  Expected: <10.0> / Actual: <null>

### `test/engine/column_moment_share_test.dart`

- `:142` — no group is designed on less than its own end moment
  Expected: a value greater than or equal to <2> / Actual: <0> / Which: is not a value greater than or equal to <2>

### `test/engine/column_reference_baseline_test.dart`

- `:67` — its sections and its steel are the numbers a reader was given
  Expected: '350x350' / Actual: '400x400' / Which: is different.
- `:95` — the group load and the floor reaction are different numbers
  Expected: a numeric value within <0.005> of <0.894> / Actual: <0.931911908938662> / Which:  differs by <0.03791190893866203>

### `test/engine/cover_needs_the_exposure_section_test.dart`

- `:46` — the wall has no cover when the project states no section
  Expected: a numeric value within <1e-9> of <35> / Actual: <null> / Which: not an <Instance of 'num'>

### `test/engine/cover_one_axis_test.dart`

- `:63` — no exposure section leaves the ribbed cover at the typed number
  Bad state: No element / dart:core                                   _Array.first / test/engine/cover_one_axis_test.dart 63:26  main.<fn>

### `test/engine/dead_storage_key_test.dart`
- `:159` — no file writes a storage key it did not already write
  Expected: empty / Actual: [


### `test/engine/element_fields_test.dart`

- `:62` — the field itself carries a module, a key, a unit and a range, and a name in both languages
  Expected: 'Service axial load on the cap' / Actual: 'Service load on the cap' / Which: is different.
- `:87` — the field itself refuses what it cannot use, and says why in words
  Expected: contains 'Service axial load on the cap' / Actual: 'The value 0 of Service load on the cap is outside the range 1 to 500000 kN.' / Which: does not contain 'Service axial load on the cap'


### `test/engine/factored_field_guard_test.dart`


### `test/engine/footing_columns_config_test.dart`

- `:228` — the footing design is the column design, on every building
  Expected: a value greater than or equal to <60> / Actual: <0> / Which: is not a value greater than or equal to <60>
- `:282` — the two paths agree on the same design for the same inputs
  Expected: a value greater than or equal to <60> / Actual: <0> / Which: is not a value greater than or equal to <60>

### `test/engine/footing_from_columns_test.dart`

- `:227` — the model path and the columns path take the same moment
  Expected: <12> / Actual: <0>

### `test/engine/footing_lateral_wired_test.dart`

- `:176` — a footing carries its own column's shear and moment, and the checks compute
  FOOTING C4-G1: H=175.40 kN · M=1848.9 kNm · case=seismic y · B=3.4000000000000004 · N 1113.2 + pad 216.8 + soil 135.3 = 1465.2 · e=1.262 m · e/B=0.371 (kern B/6=0.167, resultant outside) · sliding=pass 805.88/263.10 · ov

### `test/engine/footing_pressure_numbers_test.dart`

- `:63` — the reference building presses the soil on the numbers it was designed on: 5 floors, 12 columns, the fixture writeReferenceValues builds
  Expected: a numeric value within <0.05> of <245.1> / Actual: <238.174708201515> / Which:  differs by <6.925291798485006>

### `test/engine/footing_seismic_detailing_test.dart`

- `:61` — no seismic case: the top steel row says it cannot know
  Expected: DetailingState:<DetailingState.missing> / Actual: DetailingState:<DetailingState.applied>
- `:41` — a column in tension from the quake is named, not assumed covered
  Bad state: No element / dart:core                                              List.single / test/engine/footing_seismic_detailing_test.dart 41:16  _one

### `test/engine/footing_skipped_test.dart`

- `:135` — a config short of the soil's numbers is a row that names them
  Expected: non-empty / Actual: [] / الأعمدة مرفوضة: the column design is refused: the concrete cover; the soil density is not entered: it is the weight standing on the pad and the overburden the net pressure is taken with
- `:76` — a project with grades gets a footing under every column
  Expected: empty / Actual: [Instance of 'FootingSkipped']
- `:106` — every column in the model is either designed or named
  Expected: non-empty / Actual: Set:[]

### `test/engine/frame_in_checks_test.dart`

- `:58` — a building with no seismic run says so by name
  Expected: an object with length of <1> / Actual: [ / Instance of 'ElementCheck',
- `:74` — with a seismic run, the storey forces are summed against the base shear
  Expected: an object with length of <1> / Actual: [ / Instance of 'ElementCheck',

### `test/engine/joint_moments_test.dart`

- `:144` — the record carries every joint the space frame reached
  Expected: '197.68' / Actual: '205.02' / Which: is different.
- `:182` — the column design reads the record, and the number does not move
  Bad state: No element / dart:collection                             ListBase.firstWhere / test/engine/joint_moments_test.dart 182:22  main.<fn>

### `test/engine/l10n_key_guard_test.dart`

- `:85` — every literal tr() key is in the dictionary
  Expected: empty / Actual: [ / 'lib/engine/design/schedule/bar_schedules.dart asks for 1, the ceiling is 0:\n'

### `test/engine/lateral_pair_nets_to_zero_test.dart`

- `:63` — the push itself adds up to the storey forces
  Bad state: the frame has 7 beam line(s) and 7 of them are not designed (X1, X2, X3, Y1, Y2, Y3, Y4): a line with no design has no beam, so this frame is the columns alone and its reactions are not the building's. Design
- `:75` — the torsion pair nets to zero with a wall in the plan
  Bad state: the frame has 7 beam line(s) and 7 of them are not designed (X1, X2, X3, Y1, Y2, Y3, Y4): a line with no design has no beam, so this frame is the columns alone and its reactions are not the building's. Design

### `test/engine/layer_guard_test.dart`

- `:129` — an input does not reach into a design
  Expected: {} / Actual: { / 'lib/engine/input/loads/load_model.dart': Set:[
- `:160` — a design does not write the project
  Expected: { / 'lib/engine/design/torsion/torsion_input.dart': Set:['.modules.putIfAbsent(kTorsionModule, () ='] / }

### `test/engine/member_section_coverage_test.dart`

- `:116` — every element of the reference building has a section the card draws
  SECTIONS columns=0 beams=17 spans=17 of=29 / Expected: <12> / Actual: <0>


### `test/engine/project_store_test.dart`

- `:72` — the inputs are built from the project that was loaded
  Expected: true / Actual: <false>

### `test/engine/quantities/quantity_board_test.dart`

- `:251` — the bill of quantities every total is the sum of the parts printed beside it
  Expected: a numeric value within <1e-9> of <0.0> / Actual: <null> / Which: not an <Instance of 'num'>
- `:269` — the bill of quantities the concrete total is the parts, and the bill's own number
  Expected: a value greater than <0> / Actual: <0.0> / Which: is not a value greater than <0>
- `:242` — the bill of quantities the project designed, so the bill has parts to add
  Expected: <12> / Actual: <0>

### `test/engine/quantities/quantity_reasons_test.dart`

- `:88` — a fixed sentence is the sentence the engine produces
  Expected: empty / Actual: ['footings.not_designed'] / the dictionary and the engine write this state differently: [footings.not_designed]

### `test/engine/quantities/stair_quantities_test.dart`

- `:185` — the stair steel a marked bay with grades weighs the schedule's own rows
  Expected: not null / Actual: <null> / the stair cannot be counted because this project has not typed a slab cover: the cover is the number the stair is detailed to, and Table 4-13 raises a typed number, it does not repla
- `:177` — the stair steel with no support stated the steel is a dash, and the reason names the input
  Expected: contains 'the support at the landing level, a beam or a wall' / Actual: 'the stair cannot be counted because this project has not typed a slab cover: the cover is the number the stair is detailed to, and Table

### `test/engine/quantities/steel_vs_sheet_test.dart`

- `:266` — the bill prints the sheet's row beside each family, never added

  Null check operator used on a null value / test/engine/quantities/steel_vs_sheet_test.dart 266:40  main.<fn>
- `:192` — every family the sheet has a row for is a line in the bill
  Expected: a value greater than <0> / Actual: <0.0> / Which: is not a value greater than <0>

### `test/engine/ribbed_topping_quarter_test.dart`

- `:65` — the row names both pages it came from
  Expected: contains '6-2-1-3-1 p.6-7 carries no values' / Actual: 'topping: the app flexureAs on a one-metre strip spanning the clear space between ribs, Eq 6-4-a p.6-5; mesh: 6-2-2-2 p.6-14, 3 phi 6 per metre; perpendicu

### `test/engine/seismic_weight_reference_test.dart`

- `:162` — the weight is the building's own, and the design follows it

  Bad state: No element / dart:core                                              List.first / test/engine/seismic_weight_reference_test.dart 162:15  main.<fn>

### `test/engine/slab_top_mesh_check_test.dart`

- `:193` — item 3: nothing curtailed is not applicable, and a bad cut is refused
  Expected: CheckVerdict:<CheckVerdict.pass> / Actual: CheckVerdict:<CheckVerdict.notApplicable>

### `test/engine/stair_engine_test.dart`

- `:51` — the sheet case: every cell the engine answers
  Expected: a numeric value within <1e-9> of <16.1515997952524> / Actual: <15.674826475568917> / Which:  differs by <0.4767733196834847>

### `test/engine/stair_space_test.dart`

- `:73` — the solver, from the space a long well gets one straight flight, not two
  Expected: StairLayout:<StairLayout.straight> / Actual: StairLayout:<StairLayout.unsupported>

### `test/journey/new_project_to_slab_pdf_test.dart`

- `:161` — a new project designs a slab, draws it, and exports a PDF
  JOURNEY [1 project created and saved] name=مسار كامل files=hpmyxs95tm-0.json / JOURNEY [2 slab entered] 4.00 x 5.00 m, wu 12.00, live 3.00, fcu 30, fy 400 / JOURNEY [3 engine designed the panel] thickness 125.71428571428

### `test/l10n/arabic_digits_reach_the_field_test.dart`

- `:29` — every numeric field filter lets the Arabic-Indic digits through
  Expected: empty / Actual: [ / 'lib/screens/foundation/footings_screen.dart: the filter "[0-9.,\\-]" drops ٠',

### `test/l10n/arabic_parens_guard_test.dart`

- `:106` — the Arabic dictionary brackets no Arabic, and the count only comes down
  Expected: a value less than or equal to <53> / Actual: <58> / Which: is not a value less than or equal to <53>
- `:145` — the report and the PDF read the same rule
  Expected: a value less than or equal to <7> / Actual: <8> / Which: is not a value less than or equal to <7>

### `test/l10n/bidi_painted_order_test.dart`

- `:158` — every sentence the dictionary holds paints in its own order
  Expected: empty / Actual: [ / 'PRACTICE | lecture 2 slides 9-10: W_av = the slab load plus the grid own weight over the panel area, with the beam length entered. The factors are {0}: {1}. 6-2-4 p.6-16 prints no build-up.
- `:194` — every English sentence in the tree paints in its own order
  Expected: empty / Actual: [ / 'lib/dxf/stair_dxf.dart:329 ->  ⁦1⁩ ⁦deg⁩',

### `test/l10n/columns_engine_text_test.dart`

- `:45` — every row the columns page prints has a dictionary key
  Expected: empty / Actual: Set:[ / 'The bars the 250 mm spacing forces put {0} % on the section, against the {1} % the clause allows at this column\'s place in the frame. This is a ceiling the bars can pass while the sect

### `test/l10n/engine_text_keys_test.dart`

- `:187` — no engine getter returns a sentence it built with a value in it
  Expected: empty / Actual: [ / 'lib/engine/design/analysis/answer.dart :: absence :: needs input: {}not computed: {}review: {}'

### `test/l10n/english_finder_on_arabic_screen_test.dart`

- `:162` — no test pins an English dictionary key on an Arabic screen
  guard: offences=6 resolved=93 negatives=3 values=0 skipped=38 cap=17 / skipped finders: / test/plan_editor/plan_draw_visible_test.dart:89  tr(kNoRows

### `test/l10n/entered_zero_notes_test.dart`

- `:115` — the loose list is frozen: no note becomes a claim about an input
  Expected: empty / Actual: [ / 'engine/design/beam/beam_checks.dart\tthe moment the section carries, over the moment it was designed for',

### `test/l10n/key_guard_test.dart`

- `:66` — every display literal the deck hands to tr() is a key
  Expected: empty / Actual: [ / 'lib/screens/projects_screen.dart: The projects could not be read',

### `test/l10n/kn_unit_guard_test.dart`


### `test/l10n/latin_refs_in_arabic_test.dart`

- `:41` — every Latin reference inside Arabic is on the list, and the list only shrinks
  Expected: empty / Actual: [ / 'lib/engine/design/seismic/seismic_engine.dart\ta_vg أكبر من ⁦0.25g⁩، فالبند (1) بيطلب المركبة الرأسية لكل المنشآت.',

### `test/l10n/no_latin_sentence_test.dart`

- `:75` — no dictionary value is a Latin sentence
  Expected: empty / Actual: [ / 'λ = {0} — T1 {1} s {2} 2T_C = {3} s and the storey count {4} (8-7-3-2-2 p.137) [claim: not a transcribed reading — the page was visited, the text was not copied] -> the page was visited',

### `test/l10n/no_tashkeel_test.dart`

- `:36` — no Arabic diacritic in the app, its dictionary or its fixtures
  Expected: empty / Actual: [ / 'lib/report/doc_l10n.dart:319',

### `test/l10n/note_keys_translated_test.dart`

- `:164` — every key the code passes is in the dictionary
  Expected: empty / Actual: [ / 'The bars the 250 mm spacing forces put {0} % on the section, against the {1} % the clause allows at this column\'s place in the frame. This is a ceiling the bars can pass while the section\

### `test/l10n/raw_key_guard_test.dart`


### `test/l10n/report_arabic_register_test.dart`

- `:76` — no report string carries a spoken form or the known typo
  Expected: empty / Actual: [ / 'اللي :: the largest moment over every case the frame solved, and the case that produced it: the design moment is that one',

### `test/l10n/screen_literals_have_entries_test.dart`

- `:42` — every literal a screen translates has an entry
  Expected: empty / Actual: [ / 'lib/screens/projects_screen.dart: The projects could not be read',

### `test/l10n/sheet_language_guard_test.dart`

- `:469` — no sheet label is English the dictionary cannot translate
  sheet language: 16 carried their Arabic beside them; 195 printed through a row writer the dictionary answers; 28 marked deliberately English; 12 in debt against 45 allowed / sheet language, over the ceiling: / lib/report

### `test/painters/beam_section_geometry_test.dart`

- `:62` — the two dimensions are the section, and the call is only when asked
  Expected: Set:['250', '550'] / Actual: Set:['25', '250', '550'] / Which: larger than expected

### `test/painters/module_marks_distinct_test.dart`

- `:74` — a module with no element of its own falls back to its icon
  Expected: false / Actual: <true> / tank has no element this painter knows, so it must not be given an invented drawing

### `test/plate_kernel/notes_plate_reads_the_paper_test.dart`

- `:60` — the real S-01 carries its real notes onto A2
  Expected: empty / Actual: [ / 'these notes carry their citation inside the sentence, and a note is the rule with the reference in its own column: 8: Crack width: PASS no crack: the service moment 9.5 kN.m is b...'

### `test/report/column_section_labels_test.dart`

- `:57` — the drawn dimension is the group dimension
  Expected: a value greater than <0> / Actual: <0> / Which: is not a value greater than <0>

### `test/report/column_sheets_in_set_test.dart`

- `:68` — the set carries the columns
  SET groups=0 / لا شيء محسوب لـ"column set"، فلا تقرير يعمل: المجموعة تخرج غلافا على ورق لا وجود له. / package:astruct/report/report_set.dart 258:7      ReportSet.build

### `test/report/element_summary_pages_test.dart`

- `:290` — a refused stair is a sheet that says why, not four dashes
  The following TestFailure was thrown running a test: / Expected: not null / Actual: <null>
- `:343` — a family the project asked for and got no design is named
  The following TestFailure was thrown running a test: / Expected: not null / Actual: <null>

### `test/report/latin_digits_test.dart`

- `:28` — no entry in the report dictionary carries an Arabic-Indic digit
  Expected: empty / Actual: [ / 'The bars the 250 mm spacing forces put {0} % on the section, against the {1} % the clause allows at this column\'s place in the frame. This is a ceiling the bars can pass while the section\
- `:44` — the app dictionary carries no Arabic-Indic digit either
  Expected: empty / Actual: [ / 'the shear stress against the ceiling Eq 4-27 sets: above it the concrete is what fails, and no stirrup spacing saves the section',

### `test/report/project_data_report_test.dart`

- `:73` — the set carries the project data sheet, and the site inside it
  لا شيء محسوب لـ"project sheet"، فلا تقرير يعمل: المجموعة تخرج غلافا على ورق لا وجود له. / package:astruct/report/report_set.dart 258:7     ReportSet.build / test/report/project_data_report_test.dart 73:43  main.<fn>

### `test/report/report_set_test.dart`

- `:240` — a ribbed building gets the ribbed sheet, not a solid one
  Expected: true / Actual: <false> / the set must name the member the building has

### `test/report/site_report_test.dart`

- `:113` — the set carries the project sheet, which holds the site
  Nothing is computed for "site report", so there is no report to make: the set would be a cover over no sheets. / package:astruct/report/report_set.dart 258:7  ReportSet.build / test/report/site_report_test.dart 113:48

### `test/screens/aggregate_size_not_entered_test.dart`

- `:86` — the missing-value list is in the reader's language
  The following TestFailure was thrown running a test: / Expected: contains 'فئة التعرض للكربنة' / Actual: 'ناقص: نوع الركام · غطاء البلاطة · غطاء الكمرة · غطاء العمود · غطاء القاعدة · زمن مقاومة

### `test/screens/assumed_cover_render_test.dart`

- `:64` — a cap with no cover of its own says the 75 is assumed
  The following TestFailure was thrown running a test: / Expected: exactly one matching candidate / Actual: _TextWidgetFinder:<Found 0 widgets with text "الغطا (مم) · افتراضي ٧٥": []>

### `test/screens/beams_screen_test.dart`

- `:109` — a model that is missing inputs says which, and computes nothing
  The following TestFailure was thrown running a test: / Expected: at least one matching candidate / Actual: _TextContainingWidgetFinder:<Found 0 widgets with text containing storeyHeights: []>

### `test/screens/bill_blocker_go_test.dart`

- `:105` — the pill on the bill takes the reader to the column ends
  The following TestFailure was thrown running a test: / Expected: exactly one matching candidate / Actual: _KeyWidgetFinder:<Found 0 widgets with key [<'bill-blocker-go'>]: []>

### `test/screens/column_sketch_not_after_design_test.dart`

- `:73` — a designed column draws the section, not the inputs sketch
  The following TestFailure was thrown running a test: / Expected: at least one matching candidate / Actual: _WidgetPredicateWidgetFinder:<Found 0 widgets with widget matching predicate: []>

### `test/screens/columns_refusal_says_why_test.dart`

- `:82` — a refused column card names the field, not the grades
  The following TestFailure was thrown running a test: / Expected: true / Actual: <false>

### `test/screens/columns_screen_test.dart`

- `:182` — the section the engine designs is the section on the page
  The following TestFailure was thrown running a test: / Expected: true / Actual: <false>
- `:274` — the section the page draws carries the ties and where its numbers came from
  The following TestFailure was thrown running a test: / Expected: non-empty / Actual: []

### `test/screens/drawing_has_content_test.dart`

- `:186` — footings draws something, and it has an area
  The following TestFailure was thrown running a test: / Expected: non-empty / Actual: []
- `:186` — wind draws something, and it has an area
  The following TestFailure was thrown running a test: / Expected: non-empty / Actual: []

### `test/screens/durability_condition_row_test.dart`


### `test/screens/fire_period_unread_test.dart`

- `:116` — three hours is read now: the beam row carries 40, not a dash
  The following TestFailure was thrown running a test: / Expected: at least one matching candidate / Actual: _TextContainingWidgetFinder:<Found 0 widgets with text containing 45: []>
- `:124` — six hours: the table prints no row, and the card says so
  The following TestFailure was thrown running a test: / Expected: at least one matching candidate / Actual: _TextContainingWidgetFinder:<Found 0 widgets with text containing جدول الحريق مفيهوش صف
- `:156` — an unset aggregate is named, not defaulted to carbonate
  The following TestFailure was thrown running a test: / Expected: at least one matching candidate / Actual: _TextContainingWidgetFinder:<Found 0 widgets with text containing الركام مش محدد: []>

### `test/screens/footings_lines_named_test.dart`

- `:103` — every number on the card says which check it belongs to
  The following TestFailure was thrown running a test: / Expected: non-empty / Actual: WhereIterable<String>:[]

### `test/screens/model_3d_screen_test.dart`

- `:324` — the soil entered: the pads the design made stand under the columns, and the layer can be turned on
  The following TestFailure was thrown running a test: / Expected: null / Actual: 'the column design is refused: the concrete cover'

### `test/screens/pile_cap_owed_rows_test.dart`

- `:81` — every number the page shows is a number the project holds, before anything is touched
  The following TestFailure was thrown running a test: / Expected: <75.0> / Actual: <null>

### `test/screens/parse_finite_gate_test.dart`


### `test/screens/results_page_equals_engine_test.dart`

- `:159` — the concrete card is the board figure, and the board is the building
  Expected: contains 'columns' / Actual: Set:['slabs', 'beams'] / Which: does not contain 'columns'
- `:208` — a check whose engine ran carries its number, not the word for one nobody ran
  Expected: false / Actual: <true>

### `test/screens/results_reads_engine_test.dart`

- `:262` — the column dimensions row is the design's own columns
  Expected: true / Actual: <false>
- `:282` — a refused column row names the field the design is missing
  Expected: contains '4-13' / Actual: '⁦the concrete cover⁩' / Which: does not contain '4-13'
- `:332` — a row nothing computes says "not computed", not "not wired"
  Expected: contains 'row-by-row' / Actual: 'ترتيب الأسياخ صف ورا صف مش محسوب في المحرك لسه: الجدول بيطبع كل سيخ كنص، والمسافة الصافية مسافة بين صفوف' / Which: does not contain 'row-by-row'

### `test/screens/seismic_drawing_test.dart`

- `:68` — the seismic page draws its storeys, with their forces
  The following TestFailure was thrown running a test: / Expected: exactly one matching candidate / Actual: _WidgetPredicateWidgetFinder:<Found 0 widgets with widget matching predicate: []>

### `test/screens/slab_concentrated_load_rows_test.dart`

- `:116` — all three entered and positive: the rows are on the card, with a pair of numbers in each
  The following TestFailure was thrown running a test: / Expected: true / Actual: <false>
- `:164` — one of the three missing: no row, and no zero in its place
  The following TestFailure was thrown running a test: / Expected: true / Actual: <false>
- `:192` — zero or negative: no row, and no number invented for it
  The following TestFailure was thrown running a test: / Expected: true / Actual: <false>

### `test/screens/slab_min_steel_on_page_test.dart`

- `:102` — the page prints the floor, the steel, and who governed
  The following TestFailure was thrown running a test: / Expected: true / Actual: <false>

### `test/screens/slab_screen_test.dart`

- `:78` — changing a field changes a number on the screen
  The following StateError was thrown running a test: / Bad state: No element
- `:147` — a missing input is named, and nothing is computed
  The following TestFailure was thrown running a test: / Expected: exactly one matching candidate / Actual: _TextContainingWidgetFinder:<Found 15 widgets with text containing ناقص: [


### `test/state/settings_scope_test.dart`

- `:36` — one tap on the language, one frame
  The following assertion was thrown running a test: / The finder "Found 0 widgets with text "ع": []" (used in a call to "tap()") could not find any / matching widgets.
- `:48` — one tap on the theme, one frame
  The following assertion was thrown running a test: / The finder "Found 0 widgets with widget matching predicate: []" (used in a call to "tap()") could / not find any matching widgets.

### `test/state/slab_persist_test.dart`

- `:92` — the panel typed on the screen is in the file after a reopen, and the design off it is the engine's own
  The following TestFailure was thrown running a test: / Expected: empty / Actual: ['the clear cover']
- `:175` — a panel with a typed 0 continuous edge is a panel
  Expected: empty / Actual: ['the clear cover']

### `test/state/units_are_read_test.dart`

- `:70` — the home page prints the span in the unit it was given
  The following TestFailure was thrown running a test: / Expected: at least one matching candidate / Actual: _TextWidgetFinder:<Found 0 widgets with text "5.0": []>

### `test/tool/arabic_ceilings_test.dart`

- `:19` — no ceiling allows more Arabic than its file holds
  Expected: <0> / Actual: <1> / a ceiling allows more Arabic than its file holds: tighten it to the measured count in a commit that says where the number came from.

### `test/tool/name_collisions_are_live_test.dart`

- `:62` — every listed line still carries the name it is listed under
  Expected: empty / Actual: [ / 'lib/engine/design/schedule/bar_schedules.dart:2274 — reads "// The call a drawing writes", not linkSpacingMm'

### `test/verification_census_test.dart`

- `:22` — the inventory is 115 rows and the counts are the file's
  Expected: <120> / Actual: <130>

### `test/verification_coverage_test.dart`

- `:138` — every paired row is a row the engine file actually emits
  Expected: empty / Actual: [ / 'columns/C1-G1/steel_min: "lib/engine/design/column/column_checks.dart" never says "Longitudinal steel, minimum"',

### `test/verification_spec_test.dart`

- `:109` — a row that did not pass says what fills it, in its own verdict words
  Expected: empty / Actual: [ / 'columns/convergence: REVIEW with no line under it',


### `test/walls_page_verdicts_test.dart`

- `:317` — an intersection is REVIEW, and the end rule still runs
  Expected: contains 'UNDETERMINED' / Actual: 'this wall meets another wall: tee with W1 at its end. every joint on this wall is an end of a wall, so 6-8-3-3-3 (ج) states the concentrated steel at each one - 0.2 per cent o


## Goldens — a rendering difference on a runner, not this machine

A golden is a pixel comparison against a PNG committed to the tree, so a row
here says the pixels the runner drew differ from the file. It is not a wrong
number and not a rule that stopped holding, and the gate does not count it as
a red.

- `test/journey/layout_canvas_shot_test.dart:112` — the layout row opens the plan canvas, and the canvas paints
  LAYOUT canvases=1 painters=8 texts=5 / The following assertion was thrown while running async test code: / Golden "goldens/layout_canvas.png": Pixel test failed, 3.44%, 123767px diff detected.


### `test/journey/layout_canvas_shot_test.dart`

- `:?` — the layout row opens the plan canvas, and the canvas paints
  Expected: empty / Actual: [

### `test/screens/tools_own_member_test.dart`

- `:?` — a simply supported beam prints wL/2, wL^2/8 and 5wL^4/384EI
- `:?` — a point load at midspan prints PL/4 and PL/2

### `test/screens/seismic_storey_weights_test.dart`

- `:69` — the numbers the page shows are the model's
  Expected: '8548.2' / Actual: '8617.6' / Which: is different. / Expected: 8548.2 / Actual: 8617.6
- `:?` — the line says where the number came from and what is not in it

### `test/screens/settings_page_test.dart`

- `:?` — the settings page, Arabic, dark, at 360

### `test/quantities/walls_in_the_bill_test.dart`

- `:118` — a wall on a project whose beams are not designed refuses, it does not crash
  Expected: empty / Actual: [Instance of 'WallDesign']

### `test/engine/engine_design_functions_reach_the_app_test.dart`

- `:87` — every design function a test calls is reached from lib
  Expected: empty / Actual: [

### `test/engine/storey_weights_test.dart`

- `:25` — the reference building weighs more than its slabs
  Expected: a numeric value within <0.6> of <8548.2> / Actual: <8617.600147965535> / Which:  differs by <69.40014796553442>
- `:59` — a page opens on the model's rows, unless the engineer typed his own
  Expected: '1745.5' / Actual: '1759.3' / Which: is different. / Expected: 1745.5 / Actual: 1759.3

### `test/wiring/unwired_from_lib_test.dart`

- `:73` — every file under lib is reached from lib/main.dart, or on the register
  Expected: empty / Actual: ['lib/plate_kernel/src/plate_texts.dart'] / Expected: empty / Actual: [
- `:91` — no line on the register is stale
  Expected: empty / Actual: [

### `test/plate_kernel/beam_plate_matches_schedule_test.dart`

- `:55` — every plate row prints the groups the schedule cuts
  Expected: '3Ø12' / Actual: '4Ø12' / Which: is different. / Expected: 3Ø12 / Actual: 4Ø12