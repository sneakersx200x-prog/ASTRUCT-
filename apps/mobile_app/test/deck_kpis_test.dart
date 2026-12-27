// The six cards read the engines, and a card with no number says so.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/design/deck_kpis.dart';

void main() {
  test('no board means six cards and no number anywhere', () {
    final kpis = deckKpis(null, isAr: false);
    expect(kpis.length, 6);
    for (final k in kpis) {
      expect(k.hasValue, isFalse, reason: k.key);
      expect(k.value, isNull, reason: k.key);
    }
    expect(kNoValue, '—');
  });

  test('the six keys are the deck order', () {
    expect(deckKpis(null, isAr: false).map((k) => k.key).toList(), <String>[
      'concrete', 'steel', 'cement', 'sand', 'gravel', 'bricks',
    ]);
  });
}
