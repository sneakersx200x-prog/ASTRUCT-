// The notes that print English on an Arabic page, held by a baseline that only
// goes down.
//
// `Check` carries `noteEn`/`noteAr` as ready-made strings beside `noteKey`. A
// check built that way prints its English straight onto an Arabic page and
// never passes through tr(): nothing fails, the sentence is there, it is just
// in the wrong language. `docArabicOf` falls back from `docAr` to
// `translations` and then to the English it was given, so a sentence nobody
// translated arrives as English.
//
// The measurement on the reference project: 463 rows, 185 with a raw `noteEn`,
// 141 of them with no dictionary entry at all, and 31 distinct sentences behind
// those 141 - the same sentence repeated per element with different numbers
// baked into it. Thirty-one is the work; 141 is the count that has to reach
// zero, and this file is where it is counted.
//
// A line is `<elementId>|<check id>|<the sentence, digits as #>`. Digits are
// normalised because a number that moves is not a new leak, and the id pair
// keeps two rows that share a sentence apart.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:astruct/report/doc_l10n.dart';

String _normalise(String s) =>
    s.replaceAll(RegExp(r'[0-9]'), '#').replaceAll(RegExp(r'\s+'), ' ').trim();

void main() {
  test('no new check prints an untranslated note on an Arabic page', () {
    final Project p = referenceProject();
    final BuildingModel m = referenceBuilding(p);
    final List<ElementCheck> rows =
        checksForModel(ProjectReading.read(project: p, model: m));

    final List<String> found = <String>[];
    // The row count and the line count are different numbers: 141 rows print an
    // untranslated note, and they collapse to 128 lines because two rows of one
    // element can carry the same sentence. Both are printed so a reader of the
    // guard knows which is which.
    for (final ElementCheck ec in rows) {
      final Check c = ec.check;
      final String en = c.noteEn.trim();
      if (en.isEmpty) continue;
      // A row that carries its own Arabic, or a key, does not leak: it prints
      // the sentence the engine wrote for the page. The leak is a row with
      // neither - `note()` then hands the English back - and the first version
      // of this guard counted every row with an English note, which flagged
      // rows that were already right. The count is of rows that print English
      // on an Arabic page, not rows that have an English sentence at all.
      if (c.noteKey.isNotEmpty || c.noteAr.trim().isNotEmpty) continue;
      // The dictionary is not consulted on this path: `note()` hands `noteEn`
      // back as it stands, so a sentence that happens to have a docAr entry is
      // still printed in English. Only the row's own fields decide.
      found.add('${ec.elementId}|${c.id}|${_normalise(en)}');
    }

    final File baselineFile = File('test/l10n/raw_note_baseline.txt');
    final Set<String> baseline = baselineFile.existsSync()
        ? baselineFile
              .readAsLinesSync()
              .where((String l) => l.trim().isNotEmpty && !l.startsWith('#'))
              .toSet()
        : <String>{};

    final Set<String> distinct = found.toSet();
    final List<String> added =
        distinct.where((String l) => !baseline.contains(l)).toList();

    expect(
      added,
      isEmpty,
      reason:
          'a note with no dictionary entry reached a page:\n${added.join('\n')}\n'
          'write the sentence as a noteKey with its args, or add it to docAr. '
          'The English must not be printed on an Arabic page.',
    );

    // The baseline only goes down: a conversion that fixed rows has to say so
    // by lowering the number, or the count stops being the progress meter.
    final int stillThere = distinct.length;
    for (final String l in found) {
      // ignore: avoid_print
      print('PROBE[row]<<$l>>');
    }
    // ignore: avoid_print
    print('PROBE[leak]<<rows=${found.length} distinct=$stillThere baseline=${baseline.length}>>');
    expect(
      stillThere,
      greaterThanOrEqualTo(baseline.length),
      reason: 'the baseline holds ${baseline.length} lines and only $stillThere '
          'are still leaking: lower test/l10n/raw_note_baseline.txt to $stillThere',
    );
  });
}
