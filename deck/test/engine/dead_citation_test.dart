import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../lib/engine/results/pending_clauses.dart';

/// The other half of the citation guard: the addresses the print does NOT
/// carry.
///
/// `clause_register_guard_test` asks whether a clause cited in the code is in
/// the register. It cannot ask this question, and the difference cost a round
/// on 2026-12-28: `7-3-7-1` sat in `tool/citations.txt` with a note saying the
/// number is not printed, and no test looked at the note. The number is a
/// transposition of 7-3-3-1, the minimum spacing between bars, printed on
/// ص.٧-٦ = PDF 311; 7-3-7 is not a branch at all - ص.٧-٥ carries «٣-٢-٣-٧
/// الوصلات باللحام» and ص.٧-٦ goes from 7-3-3-1 to its items.
///
/// A guard that reads the note is not enough either, because a note is prose.
/// So the state is carried in two places that have to agree, and this file is
/// what makes them agree:
///
///   `lib/engine/results/pending_clauses.dart` - `kCitedNotPrinted`, the list
///   the app ships.
///   `docs/references/clause-state.tsv` - one row per address, state
///   `not-printed`, with the pages that were read and did not carry it.
///
/// The rule the file header states and nothing enforced until now: nothing goes
/// in the not-printed column without a page where it was looked for and not
/// found.
void main() {
  /// The state file's rows, as columns.
  ///
  /// Seven of them: address, state, page, printed, pages_read, note,
  /// code_address. Lines starting with `#` are comments, and the file says so
  /// itself, so a row is a line that is not a comment and has more than one
  /// cell.
  List<List<String>> stateRows() {
    final f = File('docs/references/clause-state.tsv');
    if (!f.existsSync()) return const [];
    final out = <List<String>>[];
    for (final line in f.readAsLinesSync()) {
      if (line.startsWith('#') || line.trim().isEmpty) continue;
      final c = line.split('\t');
      if (c.length < 2) continue;
      out.add(c);
    }
    return out;
  }

  String cell(List<String> row, int i) => i < row.length ? row[i].trim() : '';

  /// The four states the file names, and nothing else. A fifth value is a typo
  /// that reads as a state to a human and as a string to a guard.
  const states = {'confirmed', 'printed-other', 'not-printed', 'unread'};

  Set<String> notPrintedRows() => stateRows()
      .where((r) => cell(r, 1) == 'not-printed')
      .map((r) => cell(r, 0))
      .toSet();

  /// Every address the register in `tool/citations.txt` carries, in the same
  /// reading the generator uses: the first cell, whatever it holds.
  List<String> registerAddresses() {
    final f = File('tool/citations.txt');
    if (!f.existsSync()) return const [];
    final out = <String>[];
    for (final line in f.readAsLinesSync()) {
      final s = line.trim();
      if (s.isEmpty || s.startsWith('#')) continue;
      final a = s.split('|').first.trim();
      if (a.isNotEmpty) out.add(a);
    }
    return out;
  }

  /// Register rows whose own note says the number is not printed.
  ///
  /// Read for the count only. The count is the thing that would have shown
  /// 7-3-7-1 as an unexamined claim, so it is printed on every run rather than
  /// asserted: the register currently says it of more addresses than the list
  /// holds, and turning that into a red test would be reporting work as a
  /// defect.
  Set<String> registerSaysNotPrinted() {
    final out = <String>{};
    final f = File('tool/citations.txt');
    if (!f.existsSync()) return out;
    for (final line in f.readAsLinesSync()) {
      final s = line.trim();
      if (s.isEmpty || s.startsWith('#')) continue;
      final cells = s.split('|');
      if (cells.length < 2) continue;
      final note = cells.sublist(1).join('|').toLowerCase();
      if (note.contains('not printed') || note.contains('مش مطبوع')) {
        out.add(cells.first.trim());
      }
    }
    return out;
  }

  /// The addresses the code cites, read the way the other guard reads them: the
  /// print numbers its clauses in Arabic-Indic digits as often as Latin ones,
  /// and maximal runs only, so `6-2-1-1-1` is not also counted as `2-1-1-1`.
  ///
  /// Two files are left out on purpose, and both for the same reason: a list is
  /// not a citation.
  ///
  /// `clause_addresses.g.dart` is a copy of the register, so every address in
  /// the register appears there by construction. `pending_clauses.dart` is the
  /// register in Dart form, so the not-printed list itself would be read as
  /// four citations of the numbers it exists to record. Counting either would
  /// make this test say the app cites a number because a file lists it.
  Set<String> citedInLib() {
    final clause = RegExp(
      r'[0-9\u0660-\u0669]{1,2}(?:-[0-9\u0660-\u0669]{1,2}){2,4}'
      r'(?:-[\u0621-\u064A])?',
    );
    const digits = '-0123456789\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667\u0668\u0669';
    final out = <String>{};
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      if (f.path.endsWith('clause_addresses.g.dart')) continue;
      if (f.path.endsWith('results/pending_clauses.dart')) continue;
      for (final line in f.readAsLinesSync()) {
        if (line.trimLeft().startsWith('//')) continue;
        for (final m in clause.allMatches(line)) {
          final a = m.start, b = m.end;
          if (a > 0 && digits.contains(line[a - 1])) continue;
          if (b < line.length && line[b] == '-') continue;
          out.add(m.group(0)!);
        }
      }
    }
    return out;
  }

  test('the state file gives one of its four states per address', () {
    final bad = <String>[];
    for (final r in stateRows()) {
      final s = cell(r, 1);
      if (!states.contains(s)) bad.add('${cell(r, 0)} -> «$s»');
    }
    expect(bad, isEmpty,
        reason: 'a state the file does not name reads as a state and is not '
            'one:\n${bad.take(20).join('\n')}');
  });

  test('nothing is not-printed without the pages it was looked for on', () {
    final bad = <String>[];
    for (final r in stateRows()) {
      if (cell(r, 1) != 'not-printed') continue;
      final pages = cell(r, 4);
      if (pages.isEmpty || pages == '—' || pages == '-') bad.add(cell(r, 0));
    }
    expect(bad, isEmpty,
        reason: 'these say the print does not carry the number and do not say '
            'where that was looked for:\n${bad.join('\n')}');
  });

  test('the list the app ships and the state file are the same set', () {
    final rows = notPrintedRows();
    final list = kCitedNotPrinted.toSet();
    final onlyRows = rows.difference(list).toList()..sort();
    final onlyList = list.difference(rows).toList()..sort();
    expect(onlyRows, isEmpty,
        reason: 'not-printed in the state file and not on the list the app '
            'ships; a reader sent to one of these is sent to a number the '
            'print does not carry:\n${onlyRows.join('\n')}');
    expect(onlyList, isEmpty,
        reason: 'on the list and not in the state file: the claim has no page '
            'behind it, which is the one thing the list may not do:\n'
            '${onlyList.join('\n')}');
  });

  test('no address the print does not carry is cited in lib', () {
    final cited = citedInLib();
    final citedDead = notPrintedRows().where(cited.contains).toList()..sort();
    expect(citedDead, isEmpty,
        reason: 'these are not-printed and the code cites them as its own '
            'address. The register may name a number the print does not carry; '
            'the app may not:\n${citedDead.join('\n')}');
  });

  test('the guard prints its own counts', () {
    final says = registerSaysNotPrinted();
    final rows = notPrintedRows();
    print('dead citation guard: notPrinted=${kCitedNotPrinted.length} '
        'stateRows=${rows.length} '
        'registerSaysNotPrinted=${says.length} '
        'citedInLib=${rows.where(citedInLib().contains).length}');
    expect(kCitedNotPrinted.length, kCitedNotPrintedSize,
        reason: 'the not-printed list changed size; update kCitedNotPrintedSize '
            'with it, and give the new entry a not-printed row in '
            'docs/references/clause-state.tsv naming the pages');
    // The register says it of more addresses than the list holds. That gap is
    // the work remaining, printed rather than asserted: an address the register
    // says is not printed and that has no state row has no page behind the
    // claim yet.
    expect(says.length, greaterThanOrEqualTo(rows.length),
        reason: 'the state file carries a not-printed row the register never '
            'says is not printed; one of the two is describing another number');
  });
}
