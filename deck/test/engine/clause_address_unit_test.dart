import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'clause_promise_inventory.dart';

/// The promise counter's unit is a clause address in a file, not a note.
///
/// A note is prose, and prose can be re-flowed. When
/// `column_seismic_detail.dart` carried 'cl 6-8-1-3, p.6-80, naming 6-1-7' in
/// one note, the same two clauses cited on the same five rows counted once.
/// Split into one row one clause it counted twice, and the debt number moved
/// by one without a single promise being added or withdrawn. A number that
/// moves when someone formats a line is a number that measures formatting.
///
/// So the unit is (file, address): the same clause cited in four rows of one
/// file is one promise, and two clauses in one note are two. That number falls
/// when a clause is fixed or withdrawn, rises when a clause is newly cited, and
/// does not move when a note is re-flowed, split, or joined.
///
/// This file is written before the counter is changed, and it fails against the
/// note-hash counter on purpose: the failure is the measurement that the old
/// unit and the new one disagree, and by how much.
void main() {
  final literal = RegExp(r"'((?:[^'\\]|\\.)*)'");
  final clause = RegExp(r'(cl\.|ص\.|Eq \[|\b[0-9]-[0-9]-[0-9]|4-2-|6-7-|6-11-)');

  // Arabic-Indic digits are clause digits in this print: the same address is
  // written 4-2-1-2-4 and ٤-٢-١-٢-٤ in the same document. A class that reads
  // only 0-9 reports half the tree as uncited.
  const String d = '[0-9\u0660-\u0669]';
  final address = RegExp('$d{1,2}(?:-$d{1,2}){2,4}(?:-[\u0621-\u064A])?');
  final equation =
      RegExp('Eq\\s*\\[\\s*($d{1,2}\\s*-\\s*$d{1,2}(?:\\s*-\\s*[\u0621-\u064A])?[a-z]?)\\s*\\]');

  final files = Directory('lib/engine/design')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  test('the counter counts addresses, not notes', () {
    final pairs = <String>{};
    var notes = 0;
    for (final f in files) {
      // Comments carry apostrophes that would open a false literal, so the scan
      // reads code lines only - the same rule the promise counter uses.
      final source = f
          .readAsStringSync()
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      for (final m in literal.allMatches(source)) {
        final note = m.group(1)!;
        if (note.length <= 25 || !clause.hasMatch(note)) continue;
        notes++;
        for (final a in address.allMatches(note)) {
          pairs.add('${f.path}|${a.group(0)}');
        }
        for (final e in equation.allMatches(note)) {
          pairs.add('${f.path}|Eq ${e.group(1)!.replaceAll(' ', '')}');
        }
      }
    }
    expect(
      kClauseNoteHashes.length,
      pairs.length,
      reason: 'the counter counts notes ($notes notes, '
          '${kClauseNoteHashes.length} tracked); the tree cites '
          '${pairs.length} distinct (file, clause) addresses. One note that '
          'cites two clauses is one note and two promises, and a note that is '
          'split in two is the same promises again. The number has to be the '
          'addresses.',
    );
  });
}
