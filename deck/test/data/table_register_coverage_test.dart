// Every table number the code names has a row in the register.
//
// The tables screen is built from docs/references/table-page-map.tsv, so a
// table the code cites and the register never heard of is invisible on the
// screen: it is not "unread", it is absent, and an absence reads as "this app
// has no such table" rather than "nobody has opened its page". On 30 Dec 2026
// that was 28 tables behind 230 citations - chapter 7's eleven tables alone -
// and nothing failed, because nothing counted.
//
// This test counts. It reads the numbers the code names and demands a row for
// each one. A row may say UNREAD and carry no page; that is an honest record.
// Having no row at all is what fails.
//
// **In code, not in prose.** A number written inside `//` or `///` is a note
// about a reading - "the citation this used to carry named a page that holds
// table 2-1-20" - and it is not the app citing that table. Counting the two
// alike made the guard red on `2-1-20`, which no code path names and which the
// register has no row for: a false positive, and a guard that fails on prose
// teaches its reader to stop reading it. The comment-only numbers are printed
// as a report instead. That is not a licence: a number in prose that describes
// what the code does is still a wrong citation - it belongs in a report, not in
// a red build.
//
// The reading is the source, so the test never invents a page: it reports the
// file and line that named the number and leaves the row to whoever opens the
// page.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String _registerPath = 'docs/references/table-page-map.tsv';

/// Arabic-Indic digits, as the print sets them.
const String _arabicIndic = '٠١٢٣٤٥٦٧٨٩';

/// The letter the print sets for an item, against the letter the code writes.
const Map<String, String> _letters = <String, String>{
  'a': 'أ',
  'b': 'ب',
  'c': 'ج',
  'd': 'د',
  'e': 'هـ',
};

/// A table number, after normalisation: digits and dashes, and the item letter
/// the print sets inside a clause when the table is one item of it.
final RegExp _tableShape = RegExp(r'^\d+(?:-\d+)+(?:-[أ-ي])?$');

/// `جدول (٦-٧)` and `Table 6-7`, with the optional bracket and the number.
///
/// The number must sit against the word: «جدول (٦-٧)», `Table 6-7`. Reaching
// across prose to the next number fires on «below the table. §1-4» and on
// «read every table below on 2026-12-25», and a guard that demands a row for a
// clause or a date is a guard that gets switched off.
final RegExp _namedTable = RegExp(
  r'(?:جدول|(?<![A-Za-z])[Tt]able)\s*(?:رقم\s*)?[\(\[]?\s*'
  r'(\d+(?:-\d+)+(?:-[أ-يa-e])?)',
);

/// The escapes `l10n.dart` writes for the bidi isolates, and the characters
/// themselves. `جدول \u20664-11` is table 4-11: the isolate is punctuation for
/// the text renderer, not part of the number. Stripped before matching, or the
/// number reads as `20664-11`.
final RegExp _bidiEscapes = RegExp(r'\\u20[0-9a-fA-F]{2}');
final RegExp _bidiChars = RegExp('[\u2066-\u2069\u200e\u200f]');

String _normalise(String line) {
  String s = line;
  for (int i = 0; i < _arabicIndic.length; i++) {
    s = s.replaceAll(_arabicIndic[i], '$i');
  }
  s = s.replaceAll(_bidiEscapes, '');
  return s.replaceAll(_bidiChars, '');
}

/// The register's rows, read with the same rule the app reads them with: a line
/// that starts with `#` is a note, and a line with fewer than eight cells is a
/// row this reader does not understand.
Set<String> _registeredNumbers(String tsv) {
  final Set<String> out = <String>{};
  for (final String line in tsv.split('\n')) {
    final String trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final List<String> cells = line.split('\t');
    if (cells.length < 8) continue;
    out.add(_key(cells[0].trim()));
  }
  return out;
}

/// The same number written two ways is one number: the code writes `6-2-a` and
/// the register writes `6-2-أ`.
String _key(String number) {
  return number.split('-').map((String p) => _letters[p] ?? p).join('-');
}

void main() {
  test('every table the code names has a row in the register', () {
    final File register = File(_registerPath);
    expect(register.existsSync(), isTrue,
        reason: 'the table register is missing: $_registerPath');
    final Set<String> registered = _registeredNumbers(register.readAsStringSync());
    expect(registered, isNotEmpty,
        reason: 'the register parsed no row: $_registerPath');

    // Two sets: a number the code names, which the register must carry, and a
    // number only prose names, which is reported and does not fail the build.
    final Map<String, List<String>> named = <String, List<String>>{};
    final Map<String, List<String>> prose = <String, List<String>>{};
    final Directory lib = Directory('lib');
    expect(lib.existsSync(), isTrue, reason: 'no lib/ to scan');
    for (final FileSystemEntity entity
        in lib.listSync(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      if (!entity.path.endsWith('.dart') && !entity.path.endsWith('.json')) {
        continue;
      }
      // The reader's own doc comments quote example addresses (`4-3-1-3-1`) to
      // explain what a row holds. They are not citations of a table.
      if (entity.path.endsWith('lib/data/code_register.dart')) continue;
      final List<String> lines;
      try {
        lines = entity.readAsLinesSync();
      } on FileSystemException {
        continue;
      }
      for (int i = 0; i < lines.length; i++) {
        final String raw = lines[i];
        final String line = _normalise(raw);
        if (!line.contains('جدول') && !line.contains('able')) continue;
        // A comment line is prose. A literal inside code - a dictionary entry,
        // a message, a key - is the app citing the table, and it counts.
        final bool isProse = raw.trimLeft().startsWith('//');
        for (final RegExpMatch match in _namedTable.allMatches(line)) {
          final String number = _key(match.group(1)!.replaceAll('–', '-'));
          if (!_tableShape.hasMatch(number)) continue;
          (isProse ? prose : named)
              .putIfAbsent(number, () => <String>[])
              .add('${entity.path}:${i + 1}');
        }
      }
    }

    expect(named, isNotEmpty,
        reason: 'no table number was found in lib/, so this test proves nothing');

    // The prose report, printed and not asserted: it is information for whoever
    // owns the register, and a number only a comment names is not a citation.
    final List<String> proseOnly = <String>[
      for (final String number in prose.keys)
        if (!named.containsKey(number) && !registered.contains(number))
          '  $number  (${prose[number]!.length} mention'
              '${prose[number]!.length == 1 ? '' : 's'})  first at ${prose[number]!.first}',
    ]..sort();
    // ignore: avoid_print
    print('table register: ${registered.length} rows; '
        '${named.length} numbers named in code; '
        '${proseOnly.length} named only in comment prose and not in the register'
        '${proseOnly.isEmpty ? '' : ':\n${proseOnly.join('\n')}'}');

    final List<String> missing = <String>[];
    for (final String number in named.keys) {
      if (registered.contains(number)) continue;
      final List<String> where = named[number]!;
      missing.add('  $number  (${where.length} reference'
          '${where.length == 1 ? '' : 's'})  first at ${where.first}');
    }
    missing.sort();

    expect(
      missing,
      isEmpty,
      reason: 'these table numbers are named in the code and have no row in '
          '$_registerPath. Add a row for each one - UNREAD with page "-" is a '
          'record; having no row is an absence that reads as "no such table".\n'
          '${missing.join('\n')}',
    );
  });

  test('no table number is registered twice in the same book', () {
    // `8-3` and `8-7` are two different tables that share a number because they
    // are in two different books, so the key is the number and the edition.
    final Set<String> seen = <String>{};
    final List<String> repeated = <String>[];
    final List<String> lines = File(_registerPath).readAsLinesSync();
    for (int i = 0; i < lines.length; i++) {
      final String trimmed = lines[i].trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final List<String> cells = lines[i].split('\t');
      if (cells.length < 8) continue;
      final String key = '${_key(cells[0].trim())}/${cells[1].trim()}';
      if (!seen.add(key)) repeated.add('  ${cells[0].trim()} (${cells[1].trim()}) at line ${i + 1}');
    }
    expect(repeated, isEmpty,
        reason: 'a table is registered twice in the same book:\n${repeated.join('\n')}');
  });
}
