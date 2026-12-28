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
    // The engine sentences in `lib/l10n` carry Arabic-Indic digits in about
    // fifty entries (`(١، ٢، ٣، ٤)` in the walls and aggregate sentences). They
    // are a screen's words, and the branch that owns that dictionary is the one
    // that has to change them: failing this port on another agent's file is a
    // red build that says nothing about the sheets. What this file holds is the
    // sheet's dictionary, above, and the count here so the debt stays visible
    // instead of being forgotten.
    final List<String> bad = <String>[];
    translations.forEach((key, value) {
      if (arabicIndic.hasMatch(value)) bad.add(key);
    });
    // The sixty entries this file used to count as somebody else's debt were
    // converted on 2026-12-28, so the ceiling came down to zero instead of
    // staying at the number it found. A ceiling set on today's count is not a
    // guard: it lets the debt grow by one and blocks the improvement.
    expect(bad, isEmpty,
        reason: 'the app dictionary carries Arabic-Indic digits: $bad');
  });
}
