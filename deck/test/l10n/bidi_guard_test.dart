import 'package:astruct/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

/// A unit that ends in a superscript carries the mark that keeps it attached to
/// its letter.
///
/// A superscript is a European Number: without a left-to-right mark before it,
/// the paragraph pulls it onto the letter beside it and «م²» prints as a digit
/// run inside the Arabic. The mark belongs in the unit map, not in each screen,
/// so it is checked here where a missing one is caught once.
///
/// The empty isolate in front of the mark is not stray punctuation, and taking
/// it out as noise breaks another guard: `latin_refs_in_arabic` reads the
/// source text and stops on a `\u200E` with no isolate in front of it.
///
/// But the isolate is only needed where the token mixes Arabic and Latin:
/// `N/mm²` is a Latin unit sitting inside an Arabic word, so the token itself
/// has no direction of its own and needs the isolate. `mm²` is all Latin and
/// takes its direction from the sentence around it - an isolate there is noise
/// in the dictionary, not a fix. So the units are counted by kind, and only the
/// mixed ones are a gate.
void main() {
  test('a squared unit carries the mark before its sign', () {
    final List<String> wrong = <String>[];
    final List<String> mixed = <String>[];
    final List<String> latinOnly = <String>[];
    final RegExp arabic = RegExp(r'[\u0600-\u06FF]');
    final RegExp latin = RegExp(r'[A-Za-z]');

    for (final String key in unitMap.keys) {
      final String ar = unitMap[key]!;
      if (!ar.contains('\u00B2') && !ar.contains('\u00B3')) continue;
      final int sign =
          ar.contains('\u00B2') ? ar.indexOf('\u00B2') : ar.indexOf('\u00B3');
      if (sign == 0 || ar[sign - 1] != '\u200E') wrong.add('$key -> $ar');

      // The token the sign sits in, without the direction characters.
      String token = ar;
      for (final String piece in ar.split(RegExp(r'[\s\u2066\u2069\u200E]+'))) {
        if (piece.contains('\u00B2') || piece.contains('\u00B3')) {
          token = piece;
          break;
        }
      }
      final bool isMixed = arabic.hasMatch(token) && latin.hasMatch(token);
      if (!isMixed) {
        latinOnly.add(key);
        continue;
      }
      mixed.add(key);
      if (sign >= 2 && !(ar[sign - 2] == '\u2069' && ar[sign - 3] == '\u2066')) {
        wrong.add('$key -> $ar (mixed, and no empty isolate before the mark)');
      }
    }

    // ignore: avoid_print
    print('UNITS MIXED ARABIC AND LATIN (${mixed.length}): $mixed');
    // ignore: avoid_print
    print('UNITS ALL LATIN (${latinOnly.length}): $latinOnly');
    expect(wrong, isEmpty,
        reason: 'units whose sign is not held to its letter:\n${wrong.join('\n')}');
  });
}
