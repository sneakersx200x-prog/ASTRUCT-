// The printed page number and the PDF page are two different numbers, and the
// gap between them is not constant - not even inside one chapter: chapter 6
// prints 6-41 on PDF 232 and 6-55 on PDF 246, then repeats two page numbers.
// Any reader who adds a fixed offset is wrong from that point on.
//
// docs/references/table-page-map.tsv answers "which PDF page is printed 6-43"
// for every page. This test keeps it honest:
//   * every PDF page has exactly one row, so a page cannot silently disappear;
//   * a derived row is the printed page before it plus one, never a guess;
//   * a run of derived rows is closed by a read row on each side;
//   * an anchor row is only a row somebody read at 600 dpi or better;
//   * the anchor file and the map never disagree about the same page.
//
// Columns are read from the file's own header, by name. Reading them by index
// is how this test broke the moment a column was added: the header, the
// generator and the test each knew the column order separately, and nothing
// compared them.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _pageCount = 445;
const _map = 'docs/references/table-page-map.tsv';
const _anchors = 'docs/references/table-page-map-anchors.tsv';

class _Table {
  _Table(this.header, this.rows, this.col);
  final List<String> header;
  final List<List<String>> rows;
  final Map<String, int> col;
  String at(List<String> row, String name) => row[col[name]!];
}

_Table _read(String path) {
  final lines = File(path)
      .readAsLinesSync()
      .where((l) => l.trim().isNotEmpty)
      .toList();
  final headerLine = lines.firstWhere((l) => l.startsWith('#') && l.contains('|'),
      orElse: () => throw StateError('$path has no header line naming its columns'));
  final header = headerLine
      .replaceFirst('#', '')
      .split('|')
      .map((s) => s.trim())
      .toList();
  final col = {for (var i = 0; i < header.length; i++) header[i]: i};
  final rows = lines
      .where((l) => !l.startsWith('#'))
      .map((l) => l.split('\t'))
      .toList();
  return _Table(header, rows, col);
}

void main() {
  late _Table map;
  late _Table anchors;

  setUpAll(() {
    map = _read(_map);
    anchors = _read(_anchors);
  });

  test('the header names the columns the rest of this test uses', () {
    for (final name in const [
      'pdf_page', 'printed_page', 'chapter', 'page', 'front_matter_letter',
      'state', 'note',
    ]) {
      expect(map.col.containsKey(name), isTrue,
          reason: 'the map header has no "$name" column: ${map.header}');
    }
    for (final name in const ['pdf', 'printed', 'dpi', 'how']) {
      expect(anchors.col.containsKey(name), isTrue,
          reason: 'the anchor header has no "$name" column: ${anchors.header}');
    }
    for (final row in map.rows) {
      expect(row.length, map.header.length,
          reason: 'PDF ${row.first}: ${row.length} fields under '
              '${map.header.length} named columns');
    }
  });

  test('every PDF page has exactly one row, in order, and none is missing', () {
    expect(map.rows.length, _pageCount,
        reason: 'a page that drops out of the map reads as a page that does '
            'not exist, and the reader then reports a clause as missing');
    for (var i = 0; i < map.rows.length; i++) {
      expect(int.parse(map.at(map.rows[i], 'pdf_page')), i + 1,
          reason: 'row ${i + 1} is PDF page ${map.at(map.rows[i], 'pdf_page')}');
    }
  });

  test('every row states what it is', () {
    const states = [
      'read', 'derived', 'front matter letter', 'no number printed', 'unknown',
    ];
    for (final r in map.rows) {
      final state = map.at(r, 'state');
      expect(states, contains(state), reason: 'PDF ${map.at(r, 'pdf_page')}');
      if (state != 'unknown') {
        expect(map.at(r, 'printed_page'), isNot('-'),
            reason: 'PDF ${map.at(r, 'pdf_page')} is $state but prints no page');
      }
      // "no number printed" is a claim about the print, so it needs a note
      // saying somebody opened the page. "unknown" is a gap in the reading.
      if (state == 'no number printed') {
        expect(map.at(r, 'note'), isNot('-'),
            reason: 'PDF ${map.at(r, 'pdf_page')} claims no printed number with no '
                'note saying where that was checked');
      }
    }
  });

  test('a derived page is the printed page before it plus one', () {
    for (var i = 1; i < map.rows.length; i++) {
      if (map.at(map.rows[i], 'state') != 'derived') continue;
      final prev = map.rows[i - 1];
      expect(map.at(prev, 'state'), isNot('unknown'),
          reason: 'PDF ${map.at(map.rows[i], 'pdf_page')} is derived from an '
              'unknown page');
      expect(int.parse(map.at(map.rows[i], 'page')),
          int.parse(map.at(prev, 'page')) + 1,
          reason: 'PDF ${map.at(map.rows[i], 'pdf_page')} is derived as '
              '${map.at(map.rows[i], 'printed_page')} but the page before prints '
              '${map.at(prev, 'printed_page')}');
    }
  });

  test('a run of derived rows is closed by a read row on each side', () {
    var i = 0;
    while (i < map.rows.length) {
      if (map.at(map.rows[i], 'state') != 'derived') {
        i++;
        continue;
      }
      final start = i;
      while (i < map.rows.length && map.at(map.rows[i], 'state') == 'derived') {
        i++;
      }
      expect(start > 0 && map.at(map.rows[start - 1], 'state') == 'read', isTrue,
          reason: 'the derived run at PDF ${map.at(map.rows[start], 'pdf_page')} '
              'has no read row before it - a boundary nobody read is a guess');
      expect(i < map.rows.length && map.at(map.rows[i], 'state') == 'read', isTrue,
          reason: 'the derived run at PDF ${map.at(map.rows[start], 'pdf_page')} '
              'has no read row after it - a boundary nobody read is a guess');
    }
  });

  test('every anchor was read by eye at 600 dpi or better', () {
    for (final a in anchors.rows) {
      expect(anchors.at(a, 'how'), 'read',
          reason: 'PDF ${anchors.at(a, 'pdf')} is an anchor but its how is '
              '"${anchors.at(a, 'how')}"');
      expect(int.parse(anchors.at(a, 'dpi')), greaterThanOrEqualTo(600),
          reason: 'PDF ${anchors.at(a, 'pdf')} was read at ${anchors.at(a, 'dpi')} '
              'dpi; below 600 a number is a question mark, not a number');
    }
  });

  test('the map agrees with every anchor', () {
    final byPdf = {
      for (final r in map.rows) int.parse(map.at(r, 'pdf_page')): r,
    };
    for (final a in anchors.rows) {
      final pdf = int.parse(anchors.at(a, 'pdf'));
      final row = byPdf[pdf]!;
      final printed = anchors.at(a, 'printed');
      // One place decides what an anchor's state is, and this mirrors it: an
      // anchor that prints a number is "read", one that prints none is "no
      // number printed", one that prints a letter is "front matter letter".
      final expected = printed == 'none'
          ? 'no number printed'
          : printed.startsWith('letter:')
              ? 'front matter letter'
              : 'read';
      expect(map.at(row, 'state'), expected,
          reason: 'PDF $pdf is an anchor printing $printed, so the map must '
              'call it "$expected", not "${map.at(row, 'state')}"');
      if (expected == 'read') {
        expect(map.at(row, 'printed_page'), printed,
            reason: 'PDF $pdf: the anchor says $printed, the map says '
                '${map.at(row, 'printed_page')}');
      }
    }
  });

  test('the pages that break a fixed offset still read the same', () {
    // A reader who adds one constant is right up to 6-65 and wrong after it.
    const known = {232: '6-41', 246: '6-55', 282: '6-89', 287: '6-94'};
    final byPdf = {
      for (final r in map.rows) int.parse(map.at(r, 'pdf_page')): r,
    };
    for (final e in known.entries) {
      expect(map.at(byPdf[e.key]!, 'printed_page'), e.value,
          reason: 'PDF ${e.key} prints ${e.value} in the print');
    }
    expect(94 - 89, 287 - 282);
    expect(55 - 41, 246 - 232);
  });
}
