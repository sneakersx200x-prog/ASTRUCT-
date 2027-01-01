// No row prints a blank line under its verdict.
//
// The defect this guard exists for was found on 29 December: the slab's clause
// rows were given English notes only, `Check.note()` returned `noteAr` on an
// Arabic page, and the row printed an empty line where its sentence belonged.
// An empty line reads as a row with nothing to say, which is worse than a row
// saying the wrong thing in the wrong language - the engineer does not even
// know there is something he is not being told.
//
// Two things are held here:
//   * the type itself never prints a blank note and never prints English on an
//     Arabic page: a row with no Arabic note prints the missing-note marker,
//     which says the sentence is not translated instead of handing the reader
//     a whole English sentence dressed as finished work;
//   * no engine hands a row an explicitly empty Arabic note, which is the shape
//     the defect took - `noteAr: ''` is a row that had a sentence and lost it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';
import 'package:astruct/report/doc_l10n.dart';

void main() {
  tearDown(clearLanguageOverride);

  test('a row with no Arabic note prints the marker, never the English', () {
    const Check englishOnly = Check(
      id: 'test.row1',
      nameKey: 'a row with one language',
      verdict: CheckVerdict.pass,
      source: SourceRef.method('a test'),
      noteEn: 'the English sentence',
      noteAr: '',
    );
    // The marker, and not the English sentence: an English sentence on an
    // Arabic page reads as finished work in the wrong language, and nothing
    // fails. The gap is printed as a gap.
    useLanguageForSession('ar');
    // The marker as the page resolves it: a key read through the report
    // dictionary, so the row says it in the reader's language.
    expect(englishOnly.note(), docTrf('ar', kNoteNotTranslated, const <String>[]));
    expect(englishOnly.note(), isNot('the English sentence'));
    expect(englishOnly.note(), isNot(''));
    expect(RegExp(r'[\u0600-\u06FF]').hasMatch(englishOnly.note()), isTrue,
        reason: 'the marker is not in Arabic: ${englishOnly.note()}');
    // The sheet printed in English still gets the sentence.
    useLanguageForSession('en');
    expect(englishOnly.note(), 'the English sentence');
  });

  test('a row with both notes prints the page\'s own', () {
    const Check both = Check(
      id: 'test.row2',
      nameKey: 'a row with two languages',
      verdict: CheckVerdict.pass,
      source: SourceRef.method('a test'),
      noteEn: 'the English sentence',
      noteAr: 'الجملة العربية',
    );
    useLanguageForSession('ar');
    expect(both.note(), 'الجملة العربية');
    useLanguageForSession('en');
    expect(both.note(), 'the English sentence');
  });

  test('no engine hands a row an explicitly empty Arabic note', () {
    // `noteAr: ''` is the shape the defect took: a row that had a sentence and
    // lost it. A row with no Arabic at all is fine - the fallback above covers
    // it - but an empty string written out is a decision, and this is the one
    // that cost a blank line.
    final List<String> blank = <String>[];
    for (final FileSystemEntity f
        in Directory('lib/engine').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final String src = f.readAsStringSync();
      if (src.contains("noteAr: ''") || src.contains('noteAr: ""')) {
        blank.add(f.path);
      }
    }
    expect(blank, isEmpty,
        reason: 'a row with noteAr left empty prints the English line by the '
            'fallback, but the empty string is the shape the blank line came '
            'in - write the sentence or leave the field out');
  });
}
