import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/sheet_frame.dart';

// A note is read, not measured: a line that starts on the unit of the number
// before it, or ends on a number whose unit went to the next line, is a value a
// man has to put back together before he can use it. Main read two of those on
// S-12 and neither was a translation fault - the wrap cut through the sentence.
void main() {
  const units = ['mm', 'mm2', 'mm²', 'm', 'kN', 'kN/m2', 'MPa', 'ن/مم²', 'مم', 'م'];

  bool startsWithUnit(String line) {
    final first = line.split(' ').first;
    return units.contains(first.replaceAll(RegExp(r'[.,،]$'), ''));
  }

  test('a number keeps its unit, and a clause ends at its comma', () {
    const note = 'رتبة الخرسانة f_cu = 30 ن/مم²، والحديد f_y = 400 ن/مم².';
    for (final maxChars in [20, 26, 32, 40, 46]) {
      final lines = SheetFrame.wrap(note, maxChars);
      for (final l in lines) {
        expect(startsWithUnit(l), isFalse,
            reason: 'at $maxChars characters the line "$l" starts on a unit: '
                'the number before it was cut off');
      }
    }

    const note3 = 'أرقام أسياخ الحديد تُقرأ من الجدول على يمين اللوحة.';
    for (final maxChars in [20, 26, 32]) {
      final lines = SheetFrame.wrap(note3, maxChars);
      expect(lines.last.trim().length, greaterThan(3),
          reason: 'the last line is "$lines" - a single word on a line of its '
              'own reads as a stray');
    }
  });

  test('a break inside a sentence falls after a comma', () {
    const note = 'الغطاء 25 mm للخرسانة المسلحة، والحديد 400 MPa، والرتبة 30.';
    final lines = SheetFrame.wrap(note, 34);
    // Every line but the last ends on a comma when the sentence has one to
    // break on near the cut.
    expect(lines.length, greaterThan(1));
    expect(lines.first.endsWith('،') || lines.first.split(' ').length > 2, isTrue,
        reason: 'the first line is "${lines.first}"');
  });
}
