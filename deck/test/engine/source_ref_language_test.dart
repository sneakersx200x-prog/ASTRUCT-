// A citation in an Arabic page, without the English wrapped round it.
//
// The verification rows printed "ECP 203-2025 Eq 6-44, p.6-52" whole inside an
// Arabic app: the book's name, the word for an equation and the comma are the
// app's own words, and only the clause and the page belong to the book. A row
// that says its clause in English in an Arabic page is a row the engineer has
// to translate before he can look it up.
//
// The digits stay Latin, and that is the decision [pageRef] records: the book
// prints 6-52, and an app that sends him to «٦-٥٢» sends him to a page the book
// does not have.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/source_ref.dart';

/// The isolates the dictionary puts round a number, stripped: the test reads
/// the words, and the direction marks are the screen's business.
String _plain(String s) =>
    s.replaceAll(RegExp('[\u2066-\u2069\u202a-\u202e]'), '');

void main() {
  tearDown(clearLanguageOverride);

  test('an Arabic page prints the citation in Arabic, and the digits as the '
      'book prints them', () {
    useLanguageForSession('ar');
    const SourceRef clause = SourceRef.code('6-44', page: '6-52');
    final String label = _plain(clause.label);
    expect(label, contains('الكود المصري'));
    expect(label, contains('6-44'));
    expect(label, contains('ص.'));
    expect(label, isNot(contains('ECP')));
    expect(label, isNot(contains('p.')));
    expect(label, isNot(contains(', ')),
        reason: 'the separator is the Arabic comma, not the Latin one');
  });

  test('an equation and a table are words, not addresses', () {
    useLanguageForSession('ar');
    expect(_plain(const SourceRef.code('Eq 4-27', page: '4-12').label),
        contains('معادلة 4-27'));
    expect(_plain(const SourceRef.code('Table 6-12-a', page: '6-51').label),
        contains('جدول 6-12-a'));
    expect(_plain(const SourceRef.code('Eq 4-27').label), isNot(contains('Eq')));
  });

  test('an English page keeps the citation as the book prints it', () {
    useLanguageForSession('en');
    expect(const SourceRef.code('Eq 4-27', page: '4-12').label,
        'ECP 203-2025 Eq 4-27, p.4-12');
  });
}
