import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Digits are Latin everywhere; Arabic is for words.
///
/// A reference is also a run that must be isolated: `4-8` inside an Arabic
/// line comes back as `8-4`, because the dash between the two numbers is a
/// neutral character and the right-to-left paragraph decides where it sits.
/// The reader searching for the clause then reads a clause that does not
/// exist. That is not a theory - the results panel printed it.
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
/// A reference whose digits are Latin but not isolated: the dash can flip.
final RegExp _unisolated = RegExp(
  r'(?:جدول|جداول|بند|ص|table|tables|clause|p\.)\s*[\u2066\u2068\u2069\u200E]*[0-9][0-9\-\.]*',
  caseSensitive: false,
);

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

  test('a reference is isolated, so its dash cannot flip', () {
    final Set<String> baseline =
        File('test/l10n/reference_isolation_baseline.txt').existsSync()
            ? File('test/l10n/reference_isolation_baseline.txt')
                .readAsLinesSync()
                .where((String l) => l.trim().isNotEmpty)
                .toSet()
            : <String>{};
    final List<String> bad = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      for (final String line in e.readAsLinesSync()) {
        if (line.trimLeft().startsWith('//')) continue;
        for (final Match m in _unisolated.allMatches(line)) {
          final int at = m.start + m[0]!.indexOf(RegExp('[0-9]'));
          // Isolated means an isolate mark opens just before the digits:
          // \u2066 (LRI) or \u2068 (FSI).
          final String before = line.substring(0, at);
          if (before.endsWith('\u2066') || before.endsWith('\u2068')) continue;
          final String at2 =
              '${e.path}\t${line.trim().replaceAll(RegExp(r'\s+'), ' ')}';
          if (baseline.contains(at2)) continue;
          bad.add('${e.path}: ${line.trim()}');
        }
      }
    }
    expect(
      bad,
      isEmpty,
      reason: 'a reference here is not isolated, so its dash can flip in an '
          'Arabic line:\n${bad.take(20).join('\n')}',
    );
  });

  test('the guard itself catches the shape it forbids', () {
    // A guard that has never failed is not known to work: this is the line it
    // exists to stop, and it must be caught.
    expect(_reference.hasMatch("'جدول \u0662-\u0662\u0665'"), isTrue);
    expect(_reference.hasMatch("'table \u0662-25'"), isTrue);
    // A value is not a reference, so this rule says nothing about it.
    expect(_reference.hasMatch("'\u0662\u0665 مم'"), isFalse);
    // And the dash case: un-isolated is caught, isolated is allowed.
    // The same clause, written two ways: the first flips its dash in an
    // Arabic line, the second cannot.
    const String bare = 'جدول 4-8';
    const String isolated = 'جدول \u20664-8\u2069';
    bool opened(String line) {
      final Match m = _unisolated.firstMatch(line)!;
      final int at = m.start + m[0]!.indexOf(RegExp('[0-9]'));
      final String before = line.substring(0, at);
      return before.endsWith('\u2066') || before.endsWith('\u2068');
    }

    expect(opened(bare), isFalse);
    expect(opened(isolated), isTrue);
  });
}
