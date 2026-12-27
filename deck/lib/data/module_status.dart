// What each empty page is waiting for, in that page's own words.
//
// A placeholder that says "not built yet" is one sentence on ten pages, and it
// tells the reader nothing. The beam engine is thirteen files with eight test
// files behind it and its page says the same thing as the code-tables page,
// which has no engine at all. The difference is the whole point: one of those
// is a screen to build, the other is a module that does not exist yet.
//
// The sentences are English here because the dictionary is where the Arabic
// lives: every one of them is a key in `lib/engine/input/text/l10n.dart`, and
// `test/screens/module_status_test.dart` fails if one is not. A sentence typed
// beside its own Arabic is a sentence no translator ever sees.
//
// Every sentence names the files it rests on, and the same test checks that
// those files are still in the repo. A page that says "the engine is there"
// about a folder someone has since moved is worse than a page that says
// nothing, because it sends the reader looking for something that is not where
// the page said.
class ModuleStatus {
  const ModuleStatus({
    required this.exists,
    required this.missing,
    required this.evidence,
  });

  /// What is already in the repo, in the reader's words. A dictionary key.
  final String exists;

  /// What this page still waits for. A dictionary key.
  final String missing;

  /// The repo paths the two sentences above rest on, relative to `deck/`.
  final List<String> evidence;
}

/// The pages that fall through to the placeholder, by nav id.
///
/// The ids that reach a real screen are deliberately absent: their page never
/// asks for this map, and an entry here would be a sentence nobody can see.
///
/// Paths are shortened to the folder and the file name on purpose: a full path
/// inside an Arabic sentence breaks across lines in the middle of a token, and
/// the reader is left reading a path instead of a sentence. The full path is in
/// [ModuleStatus.evidence], where the test can check it.
const Map<String, ModuleStatus> moduleStatus = <String, ModuleStatus>{
  'layout': ModuleStatus(
    exists:
        'The layout engine is in the repo: layout_engine.dart in '
        'engine/design/layout suggests column positions inside the site '
        'polygon.',
    missing:
        'The screen that draws the site and the grid it suggests. Nothing '
        'calls suggestColumnLayout yet, not a screen and not a test, so its '
        'suggestions have not been checked.',
    evidence: <String>['lib/engine/design/layout/layout_engine.dart'],
  ),
  'loads': ModuleStatus(
    exists:
        'The loads engine is in the repo: engine/design/loads holds the load '
        'cases and the combination engine, and one test file reads it.',
    missing:
        'The screen: the load cases, their combinations, and which one '
        'governs.',
    evidence: <String>[
      'lib/engine/design/loads/loads_engine.dart',
      'lib/engine/design/loads/combination_engine.dart',
    ],
  ),
  'slabs': ModuleStatus(
    exists:
        'The slab engines are in the repo: engine/design/slab holds the solid '
        'slab, the ribbed slab and their checks.',
    missing:
        'The screen: the spans, the bars it picks, and the checks it runs.',
    evidence: <String>['lib/engine/design/slab'],
  ),
  'beams': ModuleStatus(
    exists:
        'The beam engine is in the repo: engine/design/beam holds the design, '
        'the crack width, the deflection and the torsion interaction, with its '
        'own tests.',
    missing:
        'The screen: the section, the bars it picks, and the checks it runs.',
    evidence: <String>[
      'lib/engine/design/beam/beam_engine.dart',
      'lib/engine/design/beam/beam_crack.dart',
      'lib/engine/design/beam/beam_deflection.dart',
    ],
  ),
  'columns': ModuleStatus(
    exists:
        'The column engine is in the repo: engine/design/column holds the '
        'design, the two-axis check, the circular column and the seismic '
        'detailing.',
    missing: 'The screen: the column, its bars, and the two-axis check.',
    evidence: <String>[
      'lib/engine/design/column/column_engine.dart',
      'lib/engine/design/column/column_biaxial_check.dart',
      'lib/engine/design/column/circular_column.dart',
      'lib/engine/design/column/column_seismic_detail.dart',
    ],
  ),
  'footings': ModuleStatus(
    exists:
        'The footing engines are in the repo: engine/design/foundation holds '
        'the isolated, combined, bearing, fence-pad and pile-cap engines. The '
        'pile cap already has a screen.',
    missing:
        'The screens for the isolated, combined and fence-pad footings.',
    evidence: <String>[
      'lib/engine/design/foundation/footing_engine.dart',
      'lib/engine/design/foundation/combined_footing_engine.dart',
      'lib/engine/design/foundation/bearing_engine.dart',
      'lib/engine/design/foundation/fence_pad_engine.dart',
      'lib/engine/design/foundation/pile_cap_engine.dart',
      'lib/screens/pile_cap_screen.dart',
    ],
  ),
  'boq': ModuleStatus(
    exists:
        'The quantity engines are in the repo: engine/design/quantities holds '
        'the concrete parts, the takeoff, the materials and the project cost.',
    missing: 'The screen: the BOQ rows, the waste, and the project cost.',
    evidence: <String>[
      'lib/engine/design/quantities/concrete_quantities.dart',
      'lib/engine/design/quantities/material_takeoff.dart',
      'lib/engine/design/quantities/project_materials.dart',
      'lib/engine/design/quantities/project_cost.dart',
    ],
  ),
  'mix': ModuleStatus(
    exists:
        'The mix and aggregate engines are in the repo: mix_design.dart in '
        'engine/design/quantities and aggregate_engine.dart in '
        'engine/design/aggregate.',
    missing:
        'The screen: the mix, its trial quantities, and the aggregate '
        'grading.',
    evidence: <String>[
      'lib/engine/design/quantities/mix_design.dart',
      'lib/engine/design/aggregate/aggregate_engine.dart',
    ],
  ),
  'reports': ModuleStatus(
    exists:
        'The report builders are in the repo: lib/report builds the PDF sheets '
        'and the Arabic shaping they need, and two sheets are tested.',
    missing:
        'The screen: the project sheets in one list, and the way out of the '
        'app to a file.',
    evidence: <String>[
      'lib/report/report_build.dart',
      'lib/report/report_shell.dart',
      'lib/report/report_fonts.dart',
      'lib/report/arabic_shape.dart',
      'test/report/slab_report_pdf_test.dart',
    ],
  ),
  'tables': ModuleStatus(
    exists:
        'There is no table module. Each code table sits inside the engine that '
        'uses it: the ribbed slab tables in slab_ribbed_two_way_tables.dart, '
        'the bar area in bar_spacing.dart, and the rest in their own engines.',
    missing:
        'Both the module and the screen: one place that holds a table once '
        'with the page it was read from, so a number on a screen can point at '
        'it.',
    evidence: <String>[
      'lib/engine/input/tools/slab_ribbed_two_way_tables.dart',
      'lib/engine/input/tools/bar_spacing.dart',
    ],
  ),
};
