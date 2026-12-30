// On head 2a62ecf83 a render of the 29 screens printed seven English sentences
// inside an Arabic page. The cause was the dictionary, not the screens: tr()
// returns the English when the key has no entry, and one key had drifted from
// its constant by a single word ("and table 6-10-1-b" against "and 6-10-1-b"),
// so the lookup missed a sentence that looked like it was already translated.
//
// What this measures: every sentence below has an Arabic entry, so a render
// cannot fall back to the English. What it does not measure: whether the screen
// hands the sentence to tr() at all, and whether the Arabic reads well. Those
// need the render, and the render is what found this.
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

const List<String> _sentences = <String>[
  'the seismic page has no input for this project',
  'the columns have no stated ends: the end condition at each end, cl 6-4-5-1, is not entered, and a column with no stated ends has no base numbers for a footing to take',
  'the exposure section of table 4-11 is not set for this project, and the crack width limit is read from it',
  'exterior, with an edge beam',
  'exterior, no edge beam',
  'Tie beam width (Inputs C98)',
  'Tie beam depth (Inputs C99)',
  'Cover to the link',
  '0.15 % at 200 mm, 0.30 % at 600 mm, linear between, per face and direction',
];

void main() {
  test('each sentence that printed English has an Arabic entry', () {
    for (final String s in _sentences) {
      expect(arOf(s), isNot(s), reason: 'no entry for: $s');
    }
  });

  // The drift, not the missing key: the constant and the map key must be the
  // same bytes. A template is translated before its slots are filled (trf), so
  // a constant that differs from its key by one word prints English and looks
  // translated in the source.
  test('a template constant and its map entry are the same string', () {
    expect(arOf(kEffectiveLengthBracingUnstated),
        isNot(kEffectiveLengthBracingUnstated),
        reason: 'the map key drifted from the constant');
    expect(arOf(kEffectiveLengthBracingUnstated), contains('{0}'),
        reason: 'the entry must keep the slot, or trf has nothing to fill');
  });
}
