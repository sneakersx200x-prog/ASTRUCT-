import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../lib/engine/results/pending_clauses.dart';

/// One state per address, four values, nothing in between.
///
/// The three lists this replaces - pending, not-printed, printed-other - were
/// three overlapping predicates over the same set, so one address could sit in
/// two of them and then there was no answer to "what is this clause". The state
/// file at docs/references/clause-state.tsv answers it once per address, and
/// this test is what keeps the answer single.
///
/// A state is a claim about the print, so each state carries the evidence that
/// makes it a claim and not a guess: `confirmed` a page, `printed-other` the
/// printed number, `not-printed` the pages that were read and did not carry it.
/// `unread` carries nothing because it claims nothing.
void main() {
  final file = File('docs/references/clause-state.tsv');

  /// address -> [state, page, printed, pagesRead, note]
  Map<String, List<String>> rows() {
    final out = <String, List<String>>{};
    if (!file.existsSync()) return out;
    for (final line in file.readAsLinesSync()) {
      if (line.startsWith('#') || line.trim().isEmpty) continue;
      final c = line.split('\t').map((e) => e.trim()).toList();
      if (c.length < 5) continue;
      out[c[0]] = c.sublist(1);
    }
    return out;
  }

  Set<String> inState(String state) => rows().entries
      .where((e) => e.value[0] == state)
      .map((e) => e.key)
      .toSet();

  /// The register's page column, by address, as the markdown carries it.
  Map<String, String> registerPages() {
    final doc = File('docs/clause-readings.md');
    final out = <String, String>{};
    if (!doc.existsSync()) return out;
    final row = RegExp(r'^\|\s*([0-9]+(?:-[0-9]+)*)\s*\|\s*([^|]*?)\s*\|\s*([^|]*?)\s*\|');
    for (final line in doc.readAsLinesSync()) {
      if (!line.startsWith('|') || '|'.allMatches(line).length != 8) continue;
      final m = row.firstMatch(line);
      if (m == null) continue;
      out[m.group(1)!] = m.group(3)!.trim();
    }
    return out;
  }

  test('the state file exists and uses only the four states', () {
    expect(file.existsSync(), isTrue,
        reason: 'docs/references/clause-state.tsv is the single state per address');
    final bad = <String>[];
    for (final e in rows().entries) {
      if (!const ['confirmed', 'printed-other', 'not-printed', 'unread']
          .contains(e.value[0])) {
        bad.add('${e.key} -> «${e.value[0]}»');
      }
    }
    expect(bad, isEmpty, reason: 'a state that is not one of the four:\n${bad.join('\n')}');
  });

  test('no address is in two states', () {
    final seen = <String, int>{};
    final dup = <String>[];
    if (!file.existsSync()) return;
    for (final line in file.readAsLinesSync()) {
      if (line.startsWith('#') || line.trim().isEmpty) continue;
      final a = line.split('\t').first.trim();
      if (a.isEmpty) continue;
      final n = (seen[a] ?? 0) + 1;
      seen[a] = n;
      if (n > 1) dup.add(a);
    }
    expect(dup, isEmpty,
        reason: 'an address in two states has no answer to what it is:\n${dup.join('\n')}');
  });

  test('not-printed names the pages it was looked for on', () {
    final bad = inState('not-printed')
        .where((a) => (rows()[a]![3]).trim() == '—' || rows()[a]![3].trim().isEmpty)
        .toList();
    expect(bad, isEmpty,
        reason: 'not-printed without the pages read is an assertion, not a '
            'measurement:\n${bad.join('\n')}');
  });

  test('confirmed carries a page, and the register carries the same page', () {
    final pages = registerPages();
    final bad = <String>[];
    for (final a in inState('confirmed')) {
      final page = rows()[a]![1].trim();
      if (page.isEmpty || page == '—' || page == '؟') {
        bad.add('$a: no page');
      } else if (!pages.containsKey(a)) {
        bad.add('$a: no register row');
      } else if (pages[a] != page) {
        bad.add('$a: state says «$page», register says «${pages[a]}»');
      }
    }
    expect(bad, isEmpty,
        reason: 'a confirmed state is a page somebody read; it may not be '
            'asserted here and nowhere in the register:\n${bad.join('\n')}');
  });

  test('printed-other carries the number the print sets', () {
    final bad = inState('printed-other')
        .where((a) => (rows()[a]![2]).trim() == '—' || rows()[a]![2].trim().isEmpty)
        .toList();
    expect(bad, isEmpty,
        reason: 'printed-other without the printed number sends the next reader '
            'to a number nobody wrote down:\n${bad.join('\n')}');
  });

  test('the two Dart lists are projections of the state file', () {
    expect(inState('unread'), kPendingClauses,
        reason: 'kPendingClauses and the unread state disagree');
    expect(inState('not-printed'), kCitedNotPrinted.toSet(),
        reason: 'kCitedNotPrinted and the not-printed state disagree');
    expect(inState('printed-other'), kPrintedOther,
        reason: 'kPrintedOther and the printed-other state disagree');
  });
}
