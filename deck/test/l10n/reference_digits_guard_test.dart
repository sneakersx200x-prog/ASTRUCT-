import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A reference keeps Latin digits; a value takes the reader's digits.
///
/// «جدول 2-25» is a heading the reader finds by the shape printed in the code,
/// so its digits stay Latin - and Arabic-Indic digits inside a right-to-left
/// line reorder the dash that joins the two numbers. «٢٥ مم» is a quantity, and
/// a quantity is written in the digits the reader counts in.
///
/// One rule, one place: this test. It fails on a reference written with
/// Arabic-Indic digits anywhere in the dictionary or the library, so the rule
/// does not depend on the next person remembering it.
///
/// The deck arrived with 16 of them already written into its engines. They are
/// recorded in `reference_digits_baseline.txt`, keyed by file and line text, and
/// this test fails on a line that is not in it - the same ratchet the Arabic
/// baseline uses. The count comes down; it never goes up.
final RegExp _arabicIndic = RegExp(r'[\u0660-\u0669\u06F0-\u06F9]');

/// A reference is a table, a clause, or a page: the word that introduces it,
/// then its numbers.
final RegExp _reference = RegExp(
  r'(?:جدول|جداول|بند|ص|table|tables|clause|p\.)\s*[\u2066\u2069\u2068\u200E]*'
  r'[\u0660-\u0669\u06F0-\u06F9]',
  caseSensitive: false,
);

void main() {
  test('a reference is written with Latin digits', () {
    final Set<String> baseline = File('test/l10n/reference_digits_baseline.txt')
        .readAsLinesSync()
        .where((String l) => l.trim().isNotEmpty)
        .toSet();
    final List<String> bad = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final List<String> lines = e.readAsLinesSync();
      for (final String line in lines) {
        if (line.trimLeft().startsWith('//')) continue;
        if (!_reference.hasMatch(line)) continue;
        // Keyed by the line's own text, not by its number: an import added
        // above a reference is not a new reference.
        final String at = '${e.path}\t${line.trim().replaceAll(RegExp(r'\s+'), ' ')}';
        if (!baseline.contains(at)) bad.add('${e.path}: ${line.trim()}');
      }
    }
    expect(
      bad,
      isEmpty,
      reason: 'these lines print a reference in Arabic-Indic digits and are not '
          'in the baseline:\n'
          '${bad.take(20).join('\n')}',
    );
  });

  test('the guard itself catches the shape it forbids', () {
    // A guard that has never failed is not known to work: this is the line it
    // exists to stop, and it must be caught.
    expect(_reference.hasMatch("'جدول \u0662-\u0662\u0665'"), isTrue);
    expect(_reference.hasMatch("'table \u0662-25'"), isTrue);
    // And the shape it must allow: a value in Arabic-Indic digits.
    expect(_reference.hasMatch("'\u0662\u0665 مم'"), isFalse);
    expect(_arabicIndic.hasMatch("'\u0662\u0665 مم'"), isTrue);
  });
}
