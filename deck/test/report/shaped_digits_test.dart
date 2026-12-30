// A shaped Arabic line keeps its digits.
//
// The shaper reverses the line into visual order and holds a Latin run
// together so a number inside an Arabic sentence still reads. Arabic-Indic
// digits were not in that run: "جدول ٤-١٣" printed as "جدول ٣١-٤", which is a
// table number pointing at a table that says something else. Every shaped
// sentence in the app goes through one function, and this is the guard on it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/report/arabic_shape.dart';

void main() {
  test('a number written in Arabic-Indic digits comes back as it went in', () {
    const List<String> numbers = <String>[
      '٤-١٣',
      '٢٥',
      '١٢٣',
      '٢٠٢٥',
      '٤-١١',
    ];
    for (final String n in numbers) {
      final String shaped = shapeArabic('جدول $n من الكود');
      expect(shaped.contains(n), isTrue,
          reason: 'the number $n came back as something else: $shaped');
    }
    // And the same number beside Latin text keeps both.
    final String mixed = shapeArabic('الغطا ٢٥ mm والجدول ٤-١٣');
    expect(mixed.contains('٢٥'), isTrue, reason: mixed);
    expect(mixed.contains('٤-١٣'), isTrue, reason: mixed);
    expect(mixed.contains('mm'), isTrue, reason: mixed);
  });
}
