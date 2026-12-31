// The bar-extension row, in Arabic, printed a storage key to the engineer.
//
// The fill-in and the note named the field the row waits for the way the code
// names it - `slab.tensionZoneEnd` - so an Arabic page read "…والناقص هو فين
// بتنتهي منطقة الشد — slab.tensionZoneEnd، المسافة من وش الركيزة". The key is
// the engine's name for the input, not the reader's.
//
// The check is the shape of the token, not its wording: a dotted lowercase
// identifier is a storage key, and a sentence a person reads does not hold one.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';

void main() {
  final RegExp storageKey = RegExp(r'\b[a-z][a-zA-Z0-9]*\.[a-z][a-zA-Z0-9]*\b');

  setUp(() => useLanguageForSession('ar'));
  tearDown(clearLanguageOverride);

  test('the Arabic row names the input in words, not by its storage key', () {
    // A 4.0 x 5.0 m panel, one continuous edge each way, and the bar-extension
    // row is the one that named the field: `tensionZoneEndMm` is null, which is
    // the state the row describes.
    final TwoWayDesign design = designTwoWaySolid(
      shortSpan: 4.0,
      longSpan: 5.0,
      wuKnm2: 12.0,
      wDeadKnm2: 6.0,
      wLiveKnm2: 2.0,
      fcu: 25,
      fy: 400,
      coverMm: 25,
      barMm: 12,
      shortContinuity: 1,
      longContinuity: 1,
      thicknessOverrideMm: 180,
    )!;
    final List<Check> rows = slabClauseChecks(design, elementId: 'S1');
    var examined = 0;
    for (final Check c in rows) {
      for (final String text in <String>[c.note(), c.fillIn()]) {
        if (text.isEmpty) continue;
        examined++;
        final Iterable<Match> hits = storageKey.allMatches(text);
        expect(hits, isEmpty,
            reason: 'the row prints a storage key to the reader: '
                '${hits.map((Match m) => m.group(0)).toList()} in "$text"');
      }
    }
    expect(examined, greaterThan(2),
        reason: 'a guard that read no row proves nothing');
  });
}
