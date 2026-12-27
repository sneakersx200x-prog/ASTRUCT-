// The digit rule, tested on the output and on the failure that made it a rule.

import 'package:astruct/design/sheet_digits.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an Arabic-Indic digit becomes its Latin counterpart', () {
    expect(latinDigits('١٥ × ١٢'), '15 × 12');
    expect(latinDigits('مبنى سكني · ٦ أدوار'), 'مبنى سكني · 6 أدوار');
    expect(latinDigits('٤٫٥٠'), '4.50');
  });

  test('the conversion never leaves the placeholder that destroyed a set', () {
    // The bug this file exists for: the replacement string was written '\$i',
    // so the index never expanded and every digit became the two characters
    // "$i". A test on the function alone would have passed - it converted
    // something - so the assertion is on the text that comes out.
    final out = latinDigits('١٢٣');
    expect(out, '123');
    expect(out.contains(r'$i'), isFalse);
    expect(hasUnprintableDigit(out), isFalse);
  });

  test('text a sheet must not print is recognised', () {
    expect(hasUnprintableDigit('مبنى سكني · ٦ أدوار'), isTrue);
    expect(hasUnprintableDigit(r'مبنى سكني · $i أدوار'), isTrue);
    expect(hasUnprintableDigit('مبنى سكني · 6 أدوار'), isFalse);
  });
}
