// Every note the flat slab engine prints has an Arabic sentence, and no Arabic
// sentence carries an Arabic-Indic digit.
//
// A number pasted into a translated string stops being the project's number: it
// was frozen at the sentence's own wording, and it changes the day the input
// changes - which is the reason the note carries its slots and the screen fills
// them, instead of the engine filling them in English.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/flat_slab.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/l10n/l10n.dart';

FlatSlabInput _panel() => const FlatSlabInput(
  spanXM: 6.0,
  spanYM: 5.0,
  thicknessMm: 200,
  coverMm: 25,
  barDiaMm: 12,
  columnXmm: 400,
  columnYmm: 400,
  columnReactionKn: 0,
  fcu: 30,
  fy: 420,
  liveLoadKnm2: 3.0,
  deadLoadKnm2: 5.0,
  panelsX: 3,
  panelsY: 3,
);

void main() {
  test('every flat slab note is Arabic, and none carries an Arabic-Indic digit', () {
    final FlatSlabResult r = flatSlabDesign(_panel());
    expect(r.checks, isNotEmpty, reason: 'the fixture designed nothing to check');
    final List<String> english = <String>[];
    final List<String> digits = <String>[];
    for (final Check c in r.checks) {
      final String key = c.noteKey();
      if (key.isEmpty) {
        continue;
      }
      final String? ar = translations[key];
      if (ar == null) {
        english.add('${c.id}: $key');
        continue;
      }
      if (RegExp(r'[\u0660-\u0669]').hasMatch(ar)) {
        digits.add('${c.id}: $ar');
      }
    }
    expect(english, isEmpty,
        reason: 'a note with no Arabic sentence, printed in English on an '
            'Arabic page: ${english.join(' | ')}');
    expect(digits, isEmpty,
        reason: 'a note with an Arabic-Indic digit in its Arabic: '
            '${digits.join(' | ')}');
  });
}
