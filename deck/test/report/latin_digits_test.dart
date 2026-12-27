import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/l10n.dart' show translations;
import 'package:astruct/report/doc_l10n.dart' show docAr, docNumber;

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

  test('no entry in the app dictionary carries an Arabic-Indic digit', () {
    final bad = <String>[];
    translations.forEach((key, value) {
      if (arabicIndic.hasMatch(value)) bad.add(key);
    });
    expect(bad, isEmpty, reason: 'entries with Arabic-Indic digits: $bad');
  });
}
