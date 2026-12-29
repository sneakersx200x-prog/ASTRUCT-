import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/l10n/l10n.dart' show translations;
import 'package:astruct/report/doc_digits.dart' show docNumber;
import 'package:astruct/report/doc_l10n.dart' show docAr;

/// Digits are Latin, in both languages and on every sheet.
///
/// The engineer reads a number in Latin digits whatever the sentence around it
/// is: an Arabic-Indic form on a workshop sheet is read as a different number,
/// and its shape changes from one face to the next. Digits are Latin the way
/// mm, m, kN and MPa are - so no sheet may print one, and no entry in either
/// dictionary may carry one.
void main() {
  final arabicIndic = RegExp(r'[\u0660-\u0669\u06F0-\u06F9]');

  test('a number is Latin on an Arabic sheet as well as an English one', () {
    expect(docNumber('ar', '4-10'), '4-10');
    expect(docNumber('en', '4-10'), '4-10');
    expect(docNumber('ar', '180.5'), '180.5');
  });

  test('no entry in the report dictionary carries an Arabic-Indic digit', () {
    final bad = <String>[];
    docAr.forEach((key, value) {
      if (arabicIndic.hasMatch(value)) bad.add(key);
    });
    expect(bad, isEmpty, reason: 'entries with Arabic-Indic digits: $bad');
  });

  test('the app dictionary carries no Arabic-Indic digit either', () {
    // This was a ceiling of sixty, and the dictionary read fifty-three: the
    // engine sentences in `lib/l10n` write their numbers the way the Arabic
    // sentence around them used to, «(1، 2، 3، 4)» in the walls and aggregate
    // rows. A ceiling is the wrong shape for this - it says "a few more are
    // fine", and the few that came in were the page numbers of the slab's own
    // clause rows. The rule is the same on a screen as on a sheet: a number is
    // Latin, because the engineer reads it Latin everywhere else. The debt is
    // paid, so the assertion is the empty set and a new digit fails at once.
    final List<String> bad = <String>[];
    translations.forEach((key, value) {
      if (arabicIndic.hasMatch(value)) bad.add(key);
    });
    expect(bad, isEmpty,
        reason: 'the app dictionary has Arabic-Indic digits: ${bad.length} '
            'entries, and the rule is that a number is Latin');
  });
}
