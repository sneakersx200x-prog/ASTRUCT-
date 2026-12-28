import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// The four forms of a counted noun, and the count that carries each one.
///
/// Arabic changes the noun with the number, so a count printed as `'$n بحر'`
/// is wrong for every count but one. This is the arithmetic of [arCount] on the
/// word the function was written for, then on a noun whose accusative is a
/// different word (بلاطة), which is the case a caller has to pass
/// `overHundred` for.
void main() {
  String ar(int n, {String? overHundred}) {
    currentLanguage = 'ar';
    final String out = arCount(
      n,
      en: 'bay',
      one: 'بحر واحد',
      two: 'بحرين',
      few: 'بحور',
      many: 'بحرًا',
      overHundred: overHundred,
    );
    currentLanguage = 'en';
    return out;
  }

  test('the count picks the form Arabic wants', () {
    expect(ar(1), 'بحر واحد');
    expect(ar(2), 'بحرين');
    expect(ar(3), '٣ بحور');
    expect(ar(10), '١٠ بحور');
    expect(ar(11), '١١ بحرًا');
    expect(ar(99), '٩٩ بحرًا');
    expect(ar(100), '١٠٠ بحرًا');
    expect(ar(103), '١٠٣ بحور');
    expect(ar(111), '١١١ بحرًا');
    expect(ar(0), '٠ بحور');
  });

  test('a noun whose accusative is its own word is passed overHundred', () {
    expect(ar(100, overHundred: 'بلاطة'), '١٠٠ بلاطة');
    expect(ar(11, overHundred: 'بلاطة'), '١١ بحرًا',
        reason: 'overHundred is for the hundreds, not for eleven');
  });

  test('the English side is the plain count', () {
    currentLanguage = 'en';
    final String one = arCount(1, en: 'bay', one: 'x', two: 'x', few: 'x', many: 'x');
    final String four = arCount(4, en: 'bay', one: 'x', two: 'x', few: 'x', many: 'x');
    expect(one, '1 bay');
    expect(four, '4 bays');
  });

  test('the digits are the Arabic side\'s own', () {
    expect(arDigits(0), '٠');
    expect(arDigits(140), '١٤٠');
    expect(arDigits(2026), '٢٠٢٦');
  });
}
