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

/// Every state `docs/references/clause-state.tsv` may hold. One list, so a new
/// state is added here and nowhere else:
///   confirmed        the clause was read, text and numbers, on the page
///   printed-other    read, and the print sets a different number
///   not-printed      looked for on named pages and not found
///   unread           not read yet
///   page-identified  the page is known and read, but no text was taken from it
const List<String> kClauseStates = [
  'confirmed',
  'printed-other',
  'not-printed',
  'unread',
  'page-identified',
];

void main() {
  final file = File('docs/references/clause-state.tsv');

  /// The join key with the register: address and item, as a pair.
  ///
  /// The letter is an item marker, never part of the number, so «4-2-2-1-6»
  /// item «ب» and item «—» are two readings and each carries its own page.
  /// A row whose item is `—` keys on the address alone, which is how a
  /// clause with no item of its own is written in the Dart lists.
  String key(String address, String item) {
    final i = item.trim();
    return i.isEmpty || i == '—' ? address : '$address|$i';
  }

  /// address -> [state, page, printed, item, pagesRead, note]
  Map<String, List<String>> rows() {
    final out = <String, List<String>>{};
    if (!file.existsSync()) return out;
    for (final line in file.readAsLinesSync()) {
      if (line.startsWith('#') || line.trim().isEmpty) continue;
      final c = line.split('\t').map((e) => e.trim()).toList();
      if (c.length < 5) continue;
      // Keyed by address AND item: one clause can carry two readings (the
      // clause itself and one item of it), and keying on the address alone let
      // the second row overwrite the first - «7-4-6» item «أ» disappeared under
      // item «ب» and the list looked like it was missing an entry.
      out[key(c[0], c.length > 4 ? c[4] : '—')] = c.sublist(1);
    }
    return out;
  }

  /// The rows in one state, keyed as the Dart lists key them.
  Set<String> inState(String state) =>
      rows().entries.where((e) => e.value[0] == state).map((e) => e.key).toSet();

  /// The same page written with Latin digits.
  ///
  /// The print numbers a page in Arabic-Indic digits («ص.٦-٩») and the chapter-6
  /// register transcribes the same page in Latin («ص.6-9»). Two spellings of one
  /// page are not two pages, and a comparison on the raw string reported the
  /// clause as read on a page the register does not carry.
  String pageDigits(String page) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final out = StringBuffer();
    for (final r in page.runes) {
      final i = arabic.runes.toList().indexOf(r);
      out.write(i < 0 ? String.fromCharCode(r) : '$i');
    }
    return out.toString();
  }

  /// The register's page column, by address + item, as the markdown carries it.
  Map<String, String> registerPages() {
    final doc = File('docs/clause-readings.md');
    final out = <String, String>{};
    if (!doc.existsSync()) return out;
    final row = RegExp(r'^\|\s*([0-9]+(?:-[0-9]+)*)\s*\|\s*([^|]*?)\s*\|\s*([^|]*?)\s*\|');
    for (final line in doc.readAsLinesSync()) {
      if (!line.startsWith('|') || '|'.allMatches(line).length != 8) continue;
      final m = row.firstMatch(line);
      if (m == null) continue;
      out[key(m.group(1)!, m.group(2)!.trim())] = m.group(3)!.trim();
    }
    return out;
  }

  test('the state file exists and uses only the five states', () {
    expect(file.existsSync(), isTrue,
        reason: 'docs/references/clause-state.tsv is the single state per address');
    final bad = <String>[];
    for (final e in rows().entries) {
      if (!kClauseStates.contains(e.value[0])) {
        bad.add('${e.key} -> «${e.value[0]}»');
      }
    }
    expect(bad, isEmpty,
        reason: 'a state that is not one of the five:\n${bad.join('\n')}');
  });

  test('no address is in two states', () {
    final seen = <String, int>{};
    final dup = <String>[];
    final lettered = <String>[];
    if (!file.existsSync()) return;
    for (final line in file.readAsLinesSync()) {
      if (line.startsWith('#') || line.trim().isEmpty) continue;
      final c = line.split('\t').map((e) => e.trim()).toList();
      if (c.isEmpty || c.first.isEmpty) continue;
      if (RegExp(r'[\u0621-\u064A]').hasMatch(c.first)) {
        lettered.add(c.first);
        continue;
      }
      final k = key(c.first, c.length > 4 ? c[4] : '—');
      final n = (seen[k] ?? 0) + 1;
      seen[k] = n;
      if (n > 1) dup.add(k);
    }
    expect(lettered, isEmpty,
        reason: 'an address that carries a letter is an address and an item glued '
            'together, and the join with the register then misses it:\n${lettered.join('\n')}');
    expect(dup, isEmpty,
        reason: 'an address and item in two states has no answer to what it is:\n${dup.join('\n')}');
  });

  test('not-printed names the pages it was looked for on', () {
    final bad = inState('not-printed')
        .where((a) => (rows()[a]![4]).trim() == '—' || rows()[a]![4].trim().isEmpty)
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
      // `a` is already the pair key: inState returns the map's own keys. Asking
      // key() for it again appended the item a second time
      // («6-2-1-3-4|أ|أ») and every lettered row read as having no register row.
      final k = a;
      if (page.isEmpty || page == '—' || page == '؟') {
        bad.add('$a: no page');
      } else if (!pages.containsKey(k)) {
        bad.add('$a item ${rows()[a]![3]}: no register row');
      } else if (pageDigits(pages[k]!) != pageDigits(page)) {
        bad.add('$a item ${rows()[a]![3]}: state says «$page», register says «${pages[k]}»');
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
