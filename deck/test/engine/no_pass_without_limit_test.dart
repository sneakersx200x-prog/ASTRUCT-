// A row may not pass without a limit.
//
// The class the review found: a Check with `limit: null` and a hard
// `verdict: pass` reads on the screen as a check that was made and held, and
// nothing on it was compared. Two such rows sat in the corbel engine beside a
// row that did compare, which is what makes it hard to see: the list looked
// checked.
//
// Two guards, because one of them alone leaves a hole. The constructor's assert
// fires the moment such a row is built, in any test that reaches it - that is
// the semantic rule. This scan reads the source for the same shape in a row no
// test happens to build yet, which the assert cannot see.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';

/// Every `Check(...)` in [source], as the text inside its parentheses.
Iterable<String> checkBlocks(String source) sync* {
  var i = 0;
  while (true) {
    i = source.indexOf('Check(', i);
    if (i < 0) return;
    var j = i + 'Check('.length;
    var depth = 1;
    String? quote;
    while (j < source.length && depth > 0) {
      final String ch = source[j];
      if (quote != null) {
        if (ch == r'\') {
          j += 2;
          continue;
        }
        if (ch == quote) quote = null;
      } else if (ch == "'" || ch == '"') {
        quote = ch;
      } else if (ch == '(') {
        depth++;
      } else if (ch == ')') {
        depth--;
      }
      j++;
    }
    yield source.substring(i, j);
    i = j;
  }
}

void main() {
  test('the row the review found is a review now, and prints as one', () {
    final Check row = Check(
      id: 'test.noLimit',
      nameKey: 'Main steel A_s',
      verdict: CheckVerdict.review,
      source: const SourceRef.code('4-2-2-5', page: '4-34'),
      value: 1200,
    );
    expect(row.verdict, CheckVerdict.review);
    expect(row.isComparable, isFalse, reason: 'there is no limit to compare');
  });

  test('no engine builds a row that passes with a null limit, written out', () {
    final RegExp barePass = RegExp(r'verdict:\s*CheckVerdict\.pass\s*[,)]');
    final RegExp nullLimit = RegExp(r'limit:\s*null');
    final List<String> bad = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String source = e.readAsStringSync();
      for (final String block in checkBlocks(source)) {
        if (barePass.hasMatch(block) && nullLimit.hasMatch(block)) {
          final int at = source.indexOf(block);
          final int line = '\n'.allMatches(source.substring(0, at)).length + 1;
          final RegExpMatch? name = RegExp(
            r"nameKey:\s*'([^']*)'",
          ).firstMatch(block);
          bad.add('${e.path}:$line ${name?.group(1) ?? '?'}');
        }
      }
    }
    expect(
      bad,
      isEmpty,
      reason:
          'a row written with a null limit and a bare pass:\n${bad.join('\n')}',
    );
  });

  _unitsGuard();

  test('no row passes on a limit that is a constant, not a comparison', () {
    // A limit written as a literal is the same defect wearing a number: 0.0 and
    // double.infinity both compare as a number and neither is a clause's limit
    // on this project. A limit that comes from a named constant is fine - the
    // constant is where the clause lives.
    final RegExp barePass = RegExp(r'verdict:\s*CheckVerdict\.pass\s*[,)]');
    final RegExp constantLimit = RegExp(
      r'limit:\s*(?:0(?:\.0+)?|double\.infinity|double\.negativeInfinity|infinity)\s*[,)]',
    );
    final List<String> bad = <String>[];
    for (final FileSystemElement in Directory('lib').listSync(recursive: true)) {
      if (FileSystemElement is! File || !FileSystemElement.path.endsWith('.dart')) {
        continue;
      }
      final String source = FileSystemElement.readAsStringSync();
      for (final String block in checkBlocks(source)) {
        if (barePass.hasMatch(block) && constantLimit.hasMatch(block)) {
          final int at = source.indexOf(block);
          final int line = '\n'.allMatches(source.substring(0, at)).length + 1;
          bad.add('${FileSystemElement.path}:$line');
        }
      }
    }
    expect(bad, isEmpty, reason: 'a pass on a constant limit:\n${bad.join('\n')}');
  });

}

// ---- the units a row compares in -------------------------------------------

/// A row whose two cells are stated in different units compares two different
/// things: a shear in kN against a capacity in kNm reads as a ratio and means
/// nothing. The model carries one unit for both cells unless the row names the
/// two, so this counts what the tree has not said yet as well as failing what it
/// said twice and differently.
void _unitsGuard() {
  test('no row states two different units for the two cells it compares', () {
    final List<String> bad = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String source = e.readAsStringSync();
      for (final String block in checkBlocks(source)) {
        final RegExpMatch? value = RegExp(
          r"valueUnit:\s*'([^']*)'",
        ).firstMatch(block);
        final RegExpMatch? limit = RegExp(
          r"limitUnit:\s*'([^']*)'",
        ).firstMatch(block);
        if (value == null || limit == null) continue;
        if (value.group(1) != limit.group(1)) {
          final int at = source.indexOf(block);
          final int line = '\n'.allMatches(source.substring(0, at)).length + 1;
          bad.add('${e.path}:$line ${value.group(1)} against ${limit.group(1)}');
        }
      }
    }
    expect(bad, isEmpty, reason: 'two units on one row:\n${bad.join('\n')}');
  });

  test('the rows that compare two numbers and state no unit are counted, and '
      'the count only goes down', () {
    var undeclared = 0;
    var comparisons = 0;
    // Named, not counted. A guard that says "one more row" and not which row
    // sends the reader through the whole tree to find it, and a number nobody
    // can act on is a number that gets ignored.
    final List<String> unnamed = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String source = e.readAsStringSync();
      for (final String block in checkBlocks(source)) {
        // `[^n]` was the first way to write this and it was wrong: `value:
        // null` matched, because the engine can take zero spaces before the
        // space and let `[^n]` eat the space itself. A qualitative row says in
        // so many words that it compares nothing, and counting it as a
        // comparison without a unit inflated this number by three - two in
        // combined_footing_rigidity and one in corbel_engine. The field is read
        // and asked whether it holds a value, not whether it starts with a
        // letter that is not n.
        bool declares(String field) {
          final m = RegExp('$field:\\s*([^,\\n]*)').firstMatch(block);
          if (m == null) return false;
          final v = m.group(1)!.trim();
          return v.isNotEmpty && !v.startsWith('null');
        }

        if (!declares('value') || !declares('limit')) continue;
        comparisons++;
        // The unit may be a literal or a field the row carries: a row that says
        // `unit: row.unit` states its unit as surely as one that writes 'kN',
        // and demanding a quote counted the field form as no unit at all.
        bool statesUnit(String field) {
          final m = RegExp('$field:\\s*([^,\\n]*)').firstMatch(block);
          if (m == null) return false;
          final v = m.group(1)!.trim();
          return v.isNotEmpty && v != "''" && v != '""';
        }

        final bool anyUnit =
            statesUnit('unit') || statesUnit('valueUnit') || statesUnit('limitUnit');
        if (!anyUnit) {
          undeclared++;
          final int at = source.indexOf(block);
          final int line = '\n'.allMatches(source.substring(0, at)).length + 1;
          final String name = RegExp("name:\s*'([^']*)'").firstMatch(block)?.group(1) ??
              RegExp('name:\s*([^,\n]*)').firstMatch(block)?.group(1)?.trim() ??
              '(no name field)';
          unnamed.add('${e.path}:$line $name');
        }
      }
    }
    // The number the tree has today. It may fall; a new row that compares two
    // numbers without saying in what unit is a row nobody can check, and it
    // shows up here as a rise.
    expect(comparisons, greaterThan(0));
    expect(
      undeclared,
      lessThanOrEqualTo(kRowsComparingWithoutAUnit),
      reason: 'a row compares two numbers and states no unit:\n'
          '${unnamed.join('\n')}',
    );
  });
}

/// Rows in the tree that compare two numbers and state no unit, measured on
/// 2026-12-27. A row may be added below this number; raising it needs a reason
/// written beside it.
///
/// Raised from 32 to 35 the same day, and not by this branch: deck-main's new
/// wall engine brought three rows that compare a number against a limit and say
/// in no unit what either one is. They are on deck-main, where the fix belongs;
/// the number here is the tree's, and this comment is the reason it rose.
/// Lowered from 35 to 34 on 29 December, and the number fell because the count
/// was corrected, not because a row was fixed: three qualitative rows
/// (`value: null`, `limit: null`) were being counted as comparisons. The
/// ceiling may only fall, so it falls with the correction.
const int kRowsComparingWithoutAUnit = 34;
