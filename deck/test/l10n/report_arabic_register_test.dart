// The report's Arabic is written, not spoken.
//
// A sheet that goes to an office is read in print: «القراية» and «وفت» are a
// report that reads as a message, and a reader who sees one stops trusting the
// numbers beside it. This guard holds the report dictionary to a list of words
// the sheet may not print, and to a baseline of the entries that already
// carry one - the same shape the engine's Arabic baseline uses, so an old
// entry is not this change's to fix but a new one is refused.
//
// The list is a list of forms, not a grammar: it catches the register a
// hurried sentence falls into, and it says so rather than pretending to check
// the language.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/report/doc_l10n.dart';

/// Words a report sheet may not print: the colloquial forms, and the typo the
/// cover printed once («وفت» for «وقت»).
const List<String> banned = <String>[
  'اللي',
  // The same word with a prefix: «واللي» is one token, so the word list above
  // read past it and a sheet printed «الحريق، واللي حكم القطاع».
  'واللي',
  'فاللي',
  'مش',
  'بيتقرا',
  'بيقرا',
  'بيطبع',
  'بتاع',
  'دلوقتي',
  'كده',
  'عشان',
  'شغال',
  'حاجة',
  'ازاي',
  'إزاي',
  'لسه',
  'بقى',
  'القراية',
  'وفت',
  'مكتوب بيدك',
];

void main() {
  test('no report string carries a spoken form or the known typo', () {
    final File baselineFile = File('test/l10n/report_arabic_baseline.txt');
    final Set<String> baseline = baselineFile.existsSync()
        ? baselineFile
              .readAsLinesSync()
              .where((String l) => l.trim().isNotEmpty)
              .toSet()
        : <String>{};

    // A word is matched as a word: «مشروع» is not «مش», and a guard that read
    // substrings would refuse every sentence about a project.
    final RegExp word = RegExp(r'[\u0600-\u06FF\u0660-\u0669]+');
    final List<String> found = <String>[];
    docAr.forEach((String key, String value) {
      final Set<String> tokens = word
          .allMatches(value)
          .map((RegExpMatch m) => m.group(0)!)
          .toSet();
      for (final String bad in banned) {
        final bool hit = bad.contains(' ')
            ? value.contains(bad)
            : tokens.contains(bad);
        if (hit) {
          final String line = '$bad :: $key';
          if (!baseline.contains(line)) found.add(line);
        }
      }
    });

    expect(
      found,
      isEmpty,
      reason:
          'a report string prints a spoken form or a typo:\n${found.join('\n')}\n'
          'write the sentence in print Arabic, or add the line to '
          'test/l10n/report_arabic_baseline.txt with the reason it stays',
    );
  });
}
