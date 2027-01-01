import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'arabic_scan.dart';

/// The engines carry no new Arabic.
///
/// An engine that prints a sentence in one language is an engine no other
/// language can use: it returns a key the screen translates, and the sentence
/// itself lives in the dictionary. Carrying both languages in the engine is not
/// a second allowed shape - the gate below counts every Arabic line that is not
/// a comment, so a two-field sentence is a line the file has to spend, and the
/// way it comes back down is the key. The deck's engines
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
  'lib/engine/design/aggregate/aggregate_engine.dart': 80,
  // جدول (٤-١٣) itself, moved out of the aggregate engine: the table is Arabic
  // in the printed code, and these two files are where it lives now. The lines
  // came out of the aggregate engine's own count, they did not arrive new.
  // place_table: 58 - data, not prose. Arabic place names from the rows of
  // table (8-2-b) p.119 and table (7-1) p.7-86, which print them in Arabic.
  // TODO English column: the English report currently prints Arabic place
  // names, because the table carries governorateAr and cityAr and nothing else.
  'lib/engine/input/site/place_table.dart': 58,
  'lib/engine/input/covers/cover_table.dart': 1,
  'lib/engine/input/covers/cover_governs.dart': 15,
  // 2 -> 3 on 29 Dec 2026: the fire line's comment names جدول (٤-١٣) beside the
  // fire clause it is now read with. A comment that names the table is the
  // citation the reader needs; it is not a sentence the engine prints.
  // 2, from tool/arabic_ceiling_report.dart on this tree. It was 3, and the
  // file holds 2: a ceiling above the count is a permitted leak, not margin.
  // The two lines are one assumption sentence in the engine's own list
  // (beam_design.dart:956), and they should be a dictionary key with the rest
  // of that list; that belongs to the patch that wrote them.
  'lib/engine/design/beam/beam_design.dart': 2,
  'lib/engine/design/beam/beam_engine.dart': 2,

  'lib/engine/design/column/column_engine.dart': 12,
  'lib/engine/design/column/column_seismic_detail.dart': 3,
  'lib/engine/design/foundation/footing_engine.dart': 3,
  // beam_model, truss_model and load_train came off this list on 30 December:
  // their refusals and the train's method line are dictionary keys now, so
  // those three files hold no Arabic a page would print. The number only comes
  // down, and it came down to zero.
  'lib/engine/design/frame/frame_joint_checks.dart': 75,
  'lib/engine/design/frame/joint_shear.dart': 24,
  'lib/engine/design/frame/load_path.dart': 2,

  'lib/engine/design/frame/seismic_frame_geometry.dart': 1,
  'lib/engine/input/project/soil_layers.dart': 15,
  'lib/engine/design/geotech/geotech_engine.dart': 157,
  'lib/engine/design/loads/combination_engine.dart': 23,
  'lib/engine/design/loads/loads_engine.dart': 3,
  // The member inventory: the list of what the building has and what the model
  // has of it, whose three sentences are printed as they are. It came in with
  // the results board and adds ten Arabic lines, no more.
  'lib/engine/design/quantities/member_inventory.dart': 8,
  'lib/engine/design/seismic/seismic_detailing.dart': 65,
  'lib/engine/design/seismic/seismic_engine.dart': 80,
  'lib/engine/design/slab/slab_engine.dart': 14,
  // Three files that carried Arabic with no entry at all. The number is what
  // the guard's own counter reads today, and it only comes down: a file that
  // gains a line stops the run by name. A ceiling written from a count is a
  // debt with a number; a ceiling with headroom is a debt that grows.
  'lib/engine/input/tools/clear_spacing.dart': 2,
  'lib/engine/results/pending_clauses.dart': 4,
  'lib/engine/design/slab/ribbed_slab.dart': 2,
  'lib/engine/design/slab/slab_thickness_path.dart': 2,
  'lib/engine/design/slab/slab_top_mesh.dart': 6,
  // The two quoted items of 6-2-1-2-3, the shape slab_top_mesh.dart carries its
  // own item in, and the Arabic half of the eleven notes the rows print. The
  // note is what the engineer reads on an Arabic phone, and it carries numbers
  // inside it, so it cannot be a dictionary key: the English sentence is not
  // the same string twice. Same trade as the stair detailing, and the count
  // only comes down.
  'lib/engine/design/slab/slab_clause_checks.dart': 44,
  // The stair's deflection sentences were Arabic in the engine and are keys
  // now: the deflection sentence and the table 4-10 exemption sentence, each
  // one key with its numbers as slots, and the Arabic in the dictionary beside
  // it. The conversion was measured, not eyeballed - the sentence printed by
  // the probe is byte for byte what it was in both languages, with the same
  // bidi marks around the same numbers, before the count was touched.
  'lib/engine/design/stair/stair_deflection.dart': 0,
  // 150 -> 142 on 1 Jan 2027: twelve sentences moved out of the engine into
  // the dictionary and the engine now asks for the key. The ceiling comes down
  // in the commit that moved them, which is the only way it can come down.
  'lib/engine/design/stair/stair_detailing.dart': 142,
  'lib/engine/design/stair/stair_engine.dart': 3,
  'lib/engine/design/stair/stair_shear.dart': 19,

  'lib/engine/design/walls/wall_clauses.dart': 13,
  // The 6-8-3-6 row's four states are a record of two strings no longer: the
  // engine holds the English key, the dictionary the Arabic, and _pair() puts
  // them together. Four arms, thirteen lines. The other twenty are the coupling
  // switches, whose Arabic is a sentence of its own with the ratio inside it,
  // and the two wall labels: those need a template and a decision, not a move.
  // The coupling route's four sentences are keys with the ratio as a slot, and
  // the 6-8-3-6 states are pairs read from the dictionary: 33 lines down to
  // thirteen. What is left is the coupling detail sentence, whose conditionals
  // sit inside the sentence, and three labels with no English twin - those need
  // a twin written and reviewed, not a move.
  'lib/engine/design/walls/wall_engine.dart': 13,
  'lib/engine/design/walls/walls_engine.dart': 179,
  'lib/engine/input/covers/cover_inputs.dart': 13,
  // Table (4-1) carries one sentence per row, in English, and the Arabic is
  // the dictionary's entry for that key. Converted row by row with the table's
  // own probe printing both languages before and after: the two outputs are
  // identical, thirty rows, the source line and the footnote.
  'lib/engine/input/loads/live_load_table.dart': 0,
  'lib/engine/input/project/case_contract.dart': 6,
  'lib/engine/input/project/project.dart': 1,
  'lib/engine/input/project/seismic_inputs.dart': 11,
  'lib/engine/input/tools/concrete_modulus.dart': 1,
  'lib/engine/input/tools/development_length.dart': 2,
  'lib/engine/input/tools/ld_rule.dart': 5,
  'lib/engine/input/tools/number_input.dart': 6,
  'lib/engine/input/tools/seismic_zones.dart': 39,
  'lib/engine/input/tools/spacing_requirement.dart': 11,
  'lib/engine/input/tools/wind_tables.dart': 22,
  'lib/engine/results/check.dart': 10,
  'lib/engine/results/punch_state.dart': 2,
  'lib/engine/results/source_ref.dart': 25,
};

void main() {
  test('no engine file gains Arabic', () {
    final Map<String, int> now = <String, int>{};
    for (final FileSystemEntity e in Directory('lib/engine').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> violations = arabicViolations(e.path, e.readAsLinesSync());
      if (violations.isNotEmpty) now[e.path] = violations.length;
    }
    // The number this guard compares against is measured, not remembered: it
    // prints what each file holds every run, so a ceiling that has drifted from
    // its file is visible in the log before it is a red. A comment line is not
    // counted at all (arabic_scan skips `//`), so every line here is code - a
    // sentence the engine would print - and that is the debt this number is.
    final List<String> measured = <String>[
      for (final MapEntry<String, int> e in now.entries)
        if ((_arabicCeilings[e.key] ?? 0) > 0)
          '${e.key}: ${e.value} Arabic lines, ceiling '
          '${_arabicCeilings[e.key]} - '
          '${e.value > _arabicCeilings[e.key]! ? 'OVER' : 'OK'}',
    ]..sort();
    // ignore: avoid_print
    print('engine arabic (code lines, comments excluded):\n${measured.join('\n')}');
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
