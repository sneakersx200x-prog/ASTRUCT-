// The columns page prints text the engine wrote: a row's name, its note, and
// the sentence that refuses a section. None of it is Arabic in the engine, and
// all of it lands on a page that is Arabic for most of its readers - so every
// one of those strings has to be a dictionary key, or the page shows English.
//
// This is the guard that was missing when checkSection interpolated its refusal
// in English and the screen passed it through tr(), which returns the string it
// was given when the dictionary has no key for it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/l10n/l10n.dart';
import '../fixtures/cover_fixture.dart';

const ColumnsConfig _config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
  fcu: 30,
  fy: 420,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

void main() {
  test('every row the columns page prints has a dictionary key', () {
    final ColumnsDesign design = workbookReferenceDesign(_config);
    final Set<String> missing = <String>{};
    var rows = 0;
    for (final ColumnGroupResult g in design.groups) {
      if (!g.active) continue;
      for (final ColumnCheck row
          // Not null here: this fixture states the bracing, and a design with
          // no stated bracing carries no groups at all - so a group in hand is
          // a group whose cap was read.
          in columnChecks(g, lambdaLimit: design.config.lambdaLimit!)) {
        rows++;
        if (!translations.containsKey(row.nameEn)) missing.add(row.nameEn);
        if (row.noteKey.isNotEmpty && !translations.containsKey(row.noteKey)) {
          missing.add(row.noteKey);
        }
      }
    }
    expect(rows, greaterThan(0), reason: 'no rows were built to check');
    expect(missing, isEmpty,
        reason: 'rows the columns page prints with no Arabic:\n'
            '${missing.join('\n')}');
  });

  test('the sentences that stop the page are dictionary keys', () {
    for (final String key in <String>[
      kSectionNoWidth,
      kSectionNoDepth,
      kSectionTooSmall,
      kEffectiveLengthUnstated,
      'The section met its own demand',
    ]) {
      expect(translations.containsKey(key), isTrue, reason: key);
    }
  });
}
