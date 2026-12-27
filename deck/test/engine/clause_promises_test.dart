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
    expect(open.length + kTestedClauseNoteHashes.length, kClauseNoteHashes.length);
    // The number is the report's: promises made, promises asserted, debt.
    expect(kTestedClauseNoteHashes.length, 7);
    // 284 -> 285 with the citation audit. column_seismic_detail.dart carried
    // 'cl 6-8-1-3, p.6-80, naming 6-1-7' in one note, and the audit made it one
    // row one clause: 'cl 6-8-1-3 (unverified: ...)' on four rows and
    // 'cl 6-1-7 (unverified: ...)' on the fifth. One note became two over the
    // same five rows. The counter counts notes, so it rose by one; no promise
    // was added, and nothing was registered that was not already cited.
    expect(open.length, 293);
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
