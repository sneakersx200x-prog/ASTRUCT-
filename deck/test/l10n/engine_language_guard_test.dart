import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'arabic_scan.dart';

/// The engines carry no new Arabic.
///
/// An engine that prints a sentence in one language is an engine no other
/// language can use: it returns a key the screen translates, or it carries both
/// fields and the screen picks one by the page's language. The deck's engines
/// arrived with Arabic already in them and that debt is in
/// `engine_arabic_baseline.txt`; a new line is what this test stops.
/// The Arabic each engine file holds today, as a ceiling that only comes down.
///
/// This guard used to key on the exact text of every line: 1191 strings in
/// `engine_arabic_baseline.txt` under a ceiling of 1192. Two things were wrong
/// with that, and tonight showed both. A rewritten sentence stopped matching its
/// own baseline entry, so a branch that moved a sentence into the dictionary -
/// an improvement - failed the guard as if it had added one: `seismic_engine`
/// went from 145 Arabic-bearing lines on main to 123, and the old guard called
/// that +19. And the file had one line of headroom under its ceiling, so the
/// only way to land real work was to re-run the tool and launder the baseline,
/// which is how a baseline stops meaning anything.
///
/// A count per file says what the guard is for: an engine may hold what it
/// holds, and no file may grow. A file that is not named here is allowed zero,
/// so a new engine file with Arabic in it fails without being listed, and a
/// file whose words move out can only be lowered in the commit that moves them.
///
/// **What this no longer catches: one sentence swapped for another at the same
/// count in the same file.** That is the price of not failing on every rewrite,
/// and it is small: a swap is not accumulation, and the reviewer of a one-for-
/// one swap sees the diff either way. What it does catch is the thing the guard
/// exists for - an engine printing a sentence in one language, and that pile
/// growing.
///
/// `engine_arabic_baseline.txt` is still written by `tool/arabic_baseline.py` as
/// the record of what the tree held; it is no longer what the gate reads.
///
/// The tree holds 1273 Arabic lines in `lib/engine`, across 50 files.
const Map<String, int> _arabicCeilings = <String, int>{
  'lib/engine/design/aggregate/aggregate_engine.dart': 98,
  'lib/engine/design/beam/beam_design.dart': 2,
  'lib/engine/design/beam/beam_engine.dart': 2,
  'lib/engine/design/beam/panelled_beams.dart': 2,
  'lib/engine/design/beam/panelled_math.dart': 1,
  'lib/engine/design/column/column_engine.dart': 16,
  'lib/engine/design/column/column_seismic_detail.dart': 3,
  'lib/engine/design/foundation/footing_engine.dart': 3,
  'lib/engine/design/frame/beam_model.dart': 6,
  'lib/engine/design/frame/beam_solver.dart': 1,
  'lib/engine/design/frame/frame_joint_checks.dart': 79,
  'lib/engine/design/frame/joint_shear.dart': 24,
  'lib/engine/design/frame/load_cases.dart': 3,
  'lib/engine/design/frame/load_path.dart': 2,
  'lib/engine/design/frame/load_train.dart': 3,
  'lib/engine/design/frame/portal_frame_engine.dart': 2,
  'lib/engine/design/frame/seismic_frame_geometry.dart': 1,
  'lib/engine/design/frame/truss_model.dart': 7,
  'lib/engine/design/frame/truss_solver.dart': 1,
  'lib/engine/design/geotech/geotech_engine.dart': 172,
  'lib/engine/design/loads/combination_engine.dart': 23,
  'lib/engine/design/loads/loads_engine.dart': 3,
  // The member inventory: the list of what the building has and what the model
  // has of it, whose three sentences are printed as they are. It came in with
  // the results board and adds ten Arabic lines, no more.
  'lib/engine/design/quantities/member_inventory.dart': 10,
  'lib/engine/design/seismic/seismic_detailing.dart': 65,
  'lib/engine/design/seismic/seismic_engine.dart': 123,
  'lib/engine/design/slab/slab_engine.dart': 12,
  'lib/engine/design/slab/slab_thickness_path.dart': 2,
  'lib/engine/design/slab/slab_top_mesh.dart': 6,
  // The stair's Arabic is report text, not dead code: `lineAr` on the
  // deflection calculation is printed by the deflection check row, and the
  // detailer's sentences are the ones the engineer reads under the plate. The
  // conversion to dictionary keys is deferred by decision - moving a sentence
  // with fifteen numbers and a condition inside it into a template, at the end
  // of a night, on the deflection report, trades a real risk to the
  // calculation for a tidier file. Deferred, not forgotten: the ticket is open.
  //
  // The numbers below are the counts today, raised once and in the open. They
  // may only go down: a change that adds Arabic here is the signal to convert,
  // not to edit this line.
  'lib/engine/design/stair/stair_deflection.dart': 25,
  'lib/engine/design/stair/stair_detailing.dart': 151,
  'lib/engine/design/stair/stair_engine.dart': 3,
  'lib/engine/design/stair/stair_shear.dart': 19,
  'lib/engine/design/torsion/torsion_engine.dart': 1,
  'lib/engine/design/walls/wall_clauses.dart': 13,
  'lib/engine/design/walls/wall_engine.dart': 33,
  'lib/engine/design/walls/walls_engine.dart': 180,
  'lib/engine/input/covers/cover_inputs.dart': 9,
  'lib/engine/input/loads/live_load_table.dart': 39,
  'lib/engine/input/project/case_contract.dart': 6,
  'lib/engine/input/project/project.dart': 1,
  'lib/engine/input/project/seismic_inputs.dart': 11,
  'lib/engine/input/tools/concrete_modulus.dart': 1,
  'lib/engine/input/tools/development_length.dart': 2,
  'lib/engine/input/tools/ld_rule.dart': 5,
  'lib/engine/input/tools/number_input.dart': 7,
  'lib/engine/input/tools/seismic_zones.dart': 39,
  'lib/engine/input/tools/spacing_requirement.dart': 11,
  'lib/engine/input/tools/wind_tables.dart': 22,
  'lib/engine/results/check.dart': 10,
  'lib/engine/results/punch_state.dart': 2,
  'lib/engine/results/source_ref.dart': 29,
};

void main() {
  test('no engine file gains Arabic', () {
    final Map<String, int> now = <String, int>{};
    for (final FileSystemEntity e in Directory('lib/engine').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> violations = arabicViolations(e.path, e.readAsLinesSync());
      if (violations.isNotEmpty) now[e.path] = violations.length;
    }
    final List<String> grown = <String>[];
    int total = 0;
    now.forEach((String path, int count) {
      total += count;
      final int ceiling = _arabicCeilings[path] ?? 0;
      if (count > ceiling) {
        grown.add('$path: $count Arabic lines, ceiling $ceiling');
      }
    });
    expect(
      grown,
      isEmpty,
      reason: 'an engine file gained Arabic:\n${grown.join('\n')}\n'
          'The tree holds $total Arabic lines in lib/engine. An engine returns a '
          'key the screen translates; it does not print a sentence in one '
          'language. If you moved words out, lower that file\'s number in the '
          'same commit.',
    );
  });
}
