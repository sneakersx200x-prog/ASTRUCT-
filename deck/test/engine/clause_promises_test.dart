import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'clause_promise_inventory.dart';

/// A note that cites a clause is a promise: the report prints it beside a
/// number, and the engineer reading it believes the clause was applied.
///
/// This harness does not check the arithmetic. It checks that no promise is
/// made without being tracked, and it counts how many are asserted by a test
/// and how many are still open debt.
void main() {
  final clause = RegExp(r'(cl\.|ص\.|Eq \[|\b[0-9]-[0-9]-[0-9]|4-2-|6-7-|6-11-)');
  final literal = RegExp(r"'((?:[^'\\]|\\.)*)'");
  final files = Directory('lib/engine/design')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  String hashOf(String path, String note) =>
      _sha1('$path|$note');

  test('every clause-citing note is tracked', () {
    final untracked = <String>[];
    final seen = <String>{};
    var occurrences = 0;
    for (final f in files) {
      // Comments carry apostrophes that would open a false literal, so the
      // scan reads code lines only.
      final source = f
          .readAsStringSync()
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      for (final m in literal.allMatches(source)) {
        final note = m.group(1)!;
        if (note.length <= 25 || !clause.hasMatch(note)) continue;
        occurrences++;
        final h = hashOf(f.path, note);
        seen.add(h);
        if (!kClauseNoteHashes.contains(h)) {
          untracked.add('${f.path}: $note');
        }
      }
    }
    expect(seen.length, kClauseNoteHashes.length,
        reason: 'the inventory is stale: $occurrences occurrences, '
            '${seen.length} distinct, ${kClauseNoteHashes.length} tracked');
    expect(untracked, isEmpty,
        reason: 'a note cites a clause but is not tracked as a promise:\n'
            '${untracked.take(10).join('\n')}');
  });

  test('the debt is counted, not hidden', () {
    final open = kClauseNoteHashes.difference(kTestedClauseNoteHashes);
    // The counts are the report's - promises made, promises asserted, debt - and
    // they are printed, not compared: a test that compares a number stops
    // checking anything the moment the number moves for an honest reason. What
    // is asserted is the set of notes: every note counted as asserted is a real
    // note, and the debt does not grow.
    printOnFailure('promises: ${kClauseNoteHashes.length}, '
        'asserted: ${kTestedClauseNoteHashes.length}, debt: ${open.length}');
    expect(kTestedClauseNoteHashes.difference(kClauseNoteHashes), isEmpty,
        reason: 'a note counted as asserted is not in the tracked set');
    expect(open.length, lessThanOrEqualTo(kDebtCeiling),
        reason: 'the debt grew to ${open.length}, over the ceiling of '
            '$kDebtCeiling: a note cites a clause and no test asserts it. '
            'Assert it, or lower the ceiling with a reason');
  });
}

/// A small, stable digest: the inventory only needs equality, not security.
String _sha1(String s) {
  var h1 = 0x811c9dc5, h2 = 0x1000193;
  for (final c in s.codeUnits) {
    h1 = (h1 ^ c) * 0x01000193 & 0xffffffff;
    h2 = (h2 + c) * 0x85ebca6b & 0xffffffff;
  }
  return (h1.toRadixString(16).padLeft(8, '0') +
          h2.toRadixString(16).padLeft(8, '0'))
      .substring(0, 12);
}
