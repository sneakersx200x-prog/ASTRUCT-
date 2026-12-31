// One thing, one name.
//
// The durability cover card printed its title as «غطاء الدوامة» and the field
// under it as «الغطاء للدوام»: one quantity, two names, on one card. A reader
// has no way to tell from the screen whether those are one requirement or two,
// and the app cannot tell either. This test asks the card what it calls the
// cover and refuses a second word.
//
// It is deliberately about the name and not about a spelling: the word itself
// was never the defect, and pinning a word would pass while two different words
// still sat side by side.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/l10n/l10n.dart';

/// The noun the value attaches to «غطاء» or «شرط»: «غطاء الظروف البيئية» and
/// «شرط الظروف البيئية» both give «الظروف».
String _coverName(String key) {
  final String value = translations[key] ?? '';
  expect(value, isNotEmpty, reason: 'no Arabic value for "$key"');
  final RegExpMatch? m =
      RegExp('(?:غطاء|شرط)\\s+([^\\s(]+)').firstMatch(value);
  expect(
    m,
    isNotNull,
    reason: 'the value of "$key" does not name a cover: $value',
  );
  return m!.group(1)!.replaceAll(RegExp('[^\\u0621-\\u064A]'), '');
}

void main() {
  test('the durability cover card names the cover with one word', () {
    final String title = _coverName('Durability cover');
    final String field = _coverName('Cover to durability');
    expect(
      title,
      field,
      reason: 'the card calls the cover «$title» in its title and «$field» '
          'at its field: one quantity with two names reads as two requirements',
    );
  });

  test('the condition the cover waits on carries the same name', () {
    // 'Durability condition' is what the engine names as missing, and it is
    // printed on the same page as the two strings above.
    expect(_coverName('Cover to durability'), _coverName('Durability condition'));
  });
}
