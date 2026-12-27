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
