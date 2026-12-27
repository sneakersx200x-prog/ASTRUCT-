import 'package:astruct/engine/input/text/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// A unit that ends in a superscript carries the mark that keeps it attached to
/// its letter.
///
/// A superscript is a European Number: without a left-to-right mark before it,
/// the paragraph pulls it onto the letter beside it and «م²» prints as a digit
/// run inside the Arabic. The mark belongs in the unit map, not in each screen,
/// so it is checked here where a missing one is caught once.
void main() {
  test('a squared unit carries the mark before its sign', () {
    final List<String> wrong = <String>[];
    for (final String latin in unitMap.keys) {
      final String ar = unitMap[latin]!;
      if (!ar.contains('\u00B2') && !ar.contains('\u00B3')) continue;
      final int sign = ar.indexOf('\u00B2') >= 0 ? ar.indexOf('\u00B2') : ar.indexOf('\u00B3');
      if (sign == 0 || ar[sign - 1] != '\u200E') wrong.add('$latin -> $ar');
    }
    expect(wrong, isEmpty, reason: 'units whose sign is not held to its letter:\n${wrong.join('\n')}');
  });

}
