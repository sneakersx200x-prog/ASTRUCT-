// A schedule's pages are even, and none of them is empty.
//
// The general bar schedule ran to seven sheets for 241 bars and the last sheet
// carried one bar at a zero fill. Nobody saw it: the sheet was not empty, it was
// thin, and every check in the exporter passed it. The rule is about the
// distribution, not about how full the paper looks - a three per cent sheet with
// a small table on it is a correct sheet, and a fill floor would fail it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plate_kernel/plate_kernel.dart';

void main() {
  // The capacities the bridge measures for A1 and A2.
  const int blocks = 6;
  const int rowsPerBlock = 48;

  test('no page is empty and no page is thinner than the average', () {
    for (final int rowCount in <int>[
      1, 2, 40, 41, 47, 48, 49, 96, 240, 241, 287, 288, 289, 500, 1000,
    ]) {
      final List<List<List<int>>> layout = PlateBridge.barScheduleLayout(
        rowCount: rowCount,
        blocksPerSheet: blocks,
        rowsPerBlock: rowsPerBlock,
      );
      expect(layout, isNotEmpty, reason: '$rowCount rows laid out nothing');
      final int pages = layout.length;
      final int floorPerPage = rowCount ~/ pages;
      for (var p = 0; p < pages; p++) {
        final List<List<int>> page = layout[p];
        expect(page, isNotEmpty, reason: '$rowCount rows: page ${p + 1} has no block');
        final int rowsOnPage = page.fold<int>(0, (a, b) => a + b.length);
        expect(rowsOnPage, greaterThan(0),
            reason: '$rowCount rows: page ${p + 1} of $pages is empty');
        expect(rowsOnPage, greaterThanOrEqualTo(floorPerPage),
            reason: '$rowCount rows: page ${p + 1} of $pages carries $rowsOnPage '
                'rows, under the $floorPerPage a page must carry');
        for (final List<int> block in page) {
          expect(block, isNotEmpty,
              reason: '$rowCount rows: a block on page ${p + 1} is empty');
        }
      }
      // Every row appears once, in order, and nowhere twice.
      final List<int> seen = <int>[
        for (final List<List<int>> page in layout)
          for (final List<int> block in page) ...block,
      ];
      expect(seen.length, rowCount);
      expect(seen, List<int>.generate(rowCount, (int i) => i));
    }
  });

  // The guard is not vacuous: a layout that packs each page to the top and
  // leaves the last one with the remainder is exactly what it must catch.
  test('the old packing fails the rule this holds', () {
    const int rowCount = 241;
    // The packing this replaced: one block of 40 rows per sheet.
    const int perSheet = 40;
    // The packing this replaced: as many full sheets as possible, then whatever
    // is left on one more.
    final List<int> pages = <int>[
      for (var first = 0; first < rowCount; first += perSheet)
        (first + perSheet > rowCount ? rowCount : first + perSheet) - first,
    ];
    expect(pages.last, 1, reason: 'the old split left a one-row sheet');
    expect(pages.last, lessThan(rowCount ~/ pages.length),
        reason: 'and that is under the average a page must carry');
  });
}
