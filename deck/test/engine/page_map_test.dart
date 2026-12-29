// The printed page number and the PDF page are two different numbers, and the
// gap between them is not constant - not even inside one chapter: chapter 6
// prints 6-41 on PDF 232 and 6-55 on PDF 246 and then repeats two page numbers.
// Any reader who adds a fixed offset is wrong from that point on.
//
// docs/references/table-page-map.tsv answers "which PDF page is printed 6-43" for
// every page. This test is the part that keeps it honest:
//   * every PDF page has exactly one row, so a page cannot silently disappear;
//   * a derived row is the previous printed page plus one, never a guess;
//   * a run of derived rows is closed by a read row on each side;
//   * an anchor row is only a row somebody read at 600 dpi or better.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _pageCount = 445;
const _map = 'docs/references/table-page-map.tsv';
const _anchors = 'docs/references/table-page-map-anchors.tsv';

List<List<String>> _rows(String path) => File(path)
    .readAsLinesSync()
    .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
    .map((l) => l.split('\t'))
    .toList();

void main() {
  late List<List<String>> map;
  late List<List<String>> anchors;

  setUpAll(() {
    map = _rows(_map);
    anchors = _rows(_anchors);
  });

  test('every PDF page has exactly one row, in order, and none is missing', () {
    expect(map.length, _pageCount,
        reason: 'a page that drops out of the map reads as a page that does '
            'not exist, and the reader then reports a clause as missing');
    for (var i = 0; i < map.length; i++) {
      expect(int.parse(map[i][0]), i + 1,
          reason: 'row ${i + 1} is PDF page ${map[i][0]}; rows must be one per '
              'page in order so a gap cannot hide');
    }
  });

  test('every row states what it is: read, derived or unknown', () {
    for (final r in map) {
      expect(['read', 'derived', 'unknown'], contains(r[4]),
          reason: 'PDF ${r[0]} has state "${r[4]}"');
      if (r[4] != 'unknown') {
        expect(r[1], isNot('-'), reason: 'PDF ${r[0]} is ${r[4]} but prints no page');
      }
    }
  });

  test('a derived page is the printed page before it plus one', () {
    for (var i = 1; i < map.length; i++) {
      if (map[i][4] != 'derived') continue;
      final prev = map[i - 1];
      expect(prev[4], isNot('unknown'),
          reason: 'PDF ${map[i][0]} is derived from an unknown page');
      final prevPage = int.parse(prev[3]);
      expect(int.parse(map[i][3]), prevPage + 1,
          reason: 'PDF ${map[i][0]} is derived as ${map[i][1]} but the page '
              'before it prints ${prev[1]}');
    }
  });

  test('a run of derived rows is closed by a read row on each side', () {
    var i = 0;
    while (i < map.length) {
      if (map[i][4] != 'derived') {
        i++;
        continue;
      }
      final start = i;
      while (i < map.length && map[i][4] == 'derived') {
        i++;
      }
      expect(start > 0 && map[start - 1][4] == 'read', isTrue,
          reason: 'the derived run at PDF ${map[start][0]} has no read row '
              'before it - a boundary nobody read is a guess');
      expect(i < map.length && map[i][4] == 'read', isTrue,
          reason: 'the derived run at PDF ${map[start][0]} has no read row '
              'after it - a boundary nobody read is a guess');
    }
  });

  test('every anchor was read by eye at 600 dpi or better', () {
    for (final a in anchors) {
      expect(a[3], 'read',
          reason: 'PDF ${a[0]} is an anchor but its how is "${a[3]}"');
      expect(int.parse(a[2]), greaterThanOrEqualTo(600),
          reason: 'PDF ${a[0]} was read at ${a[2]} dpi; below 600 a number is '
              'a question mark, not a number');
    }
  });

  test('the four pages that break a fixed offset still read the same', () {
    // These are the cases that make the map necessary: a reader who adds one
    // constant is right up to 6-65 and wrong after it. If somebody replaces
    // the anchors with arithmetic, this test fails on the printed number.
    const known = {232: '6-41', 246: '6-55', 282: '6-89', 287: '6-94'};
    final byPdf = {for (final r in map) int.parse(r[0]): r};
    for (final e in known.entries) {
      expect(byPdf[e.key]![1], e.value,
          reason: 'PDF ${e.key} prints ${e.value} in the print');
    }
    // 282 prints 6-89 and 287 prints 6-94: five pages apart, five numbers
    // apart, so this stretch needs no unnumbered page between them. 232 to 246
    // is fourteen pages for fourteen numbers. Neither stretch may be replaced
    // by a single offset for the chapter.
    expect(94 - 89, 287 - 282);
    expect(55 - 41, 246 - 232);
  });

  test('the map agrees with every anchor', () {
    final byPdf = {for (final r in map) int.parse(r[0]): r};
    for (final a in anchors) {
      final row = byPdf[int.parse(a[0])]!;
      expect(row[4], 'read', reason: 'PDF ${a[0]} is an anchor but the map '
          'calls it "${row[4]}"');
      expect(row[1], a[1],
          reason: 'PDF ${a[0]}: the anchor says ${a[1]}, the map says ${row[1]}');
    }
  });
}
