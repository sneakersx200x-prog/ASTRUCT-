// The schedule table, tested on the drawing it produces.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

const rows = <List<String>>[
  ['C1', '400x600', '8Ø20', '3Ø8@200', '40'],
  ['C2', '300x500', '6Ø16', '2Ø8@200', '40'],
];

void main() {
  const table = ScheduleTable(
    title: 'COLUMN SCHEDULE',
    columns: columnScheduleHeadings,
    rows: rows,
  );
  final view = table.view();

  test('every heading and every value is printed once', () {
    final texts = view.view.entities.whereType<Txt>().map((t) => t.text).toList();
    for (final c in columnScheduleHeadings) {
      expect(texts.where((t) => t == c.heading).length, 1, reason: c.heading);
    }
    for (final row in rows) {
      for (final v in row) {
        expect(texts.contains(v), isTrue, reason: v);
      }
    }
    expect(texts.length, columnScheduleHeadings.length + rows.length * 5);
  });

  test('the rows are ruled, and the heading row sits above them', () {
    final lines = view.view.entities
        .whereType<Seg>()
        .where((s) => (s.a.y - s.b.y).abs() < 0.01)
        .toList();
    expect(lines.length, rows.length + 1);
    final ys = lines.map((s) => s.a.y).toList()..sort();
    for (var i = 1; i < ys.length; i++) {
      expect(ys[i] - ys[i - 1], closeTo(table.rowHeightMm * 20, 0.01));
    }
  });

  test('the table passes the sheet check with a typical detail beside it', () {
    final result = const LayoutEngine().compose(
      views: const <PlateView>[],
      viewsAt: (d) => <PlateView>[
        ScheduleTable(
          title: 'COLUMN SCHEDULE',
          columns: columnScheduleHeadings,
          rows: rows,
          scaleDenominator: d,
        ).view(),
        ...const ColumnPlate(
          input: ColumnPlateInput(
            mark: 'C1',
            widthMm: 400,
            depthMm: 600,
            coverMm: 40,
            bars: <ColumnBarSet>[ColumnBarSet(mark: '1', diameterMm: 20, count: 8)],
            tieDiameterMm: 8,
            tieSpacingMm: 200,
            tieLegs: 3,
          ),
        ).views(),
      ],
      paper: const Paper(size: PaperSize.a2),
      block: const TitleBlock(
        project: '',
        title: 'COLUMNS',
        sheetNo: 'S-06',
        revision: 'A',
      ),
    );
    expect(result.ok, isTrue, reason: result.refusals.join('; '));
    final sheet = result.sheets.first;
    final tally = <String, int>{};
    final prims = const Emitter().sheet(sheet, tally: tally);
    for (final f in const SelfCheck().run(sheet, prims, tally: tally)) {
      expect(f.pass, isTrue, reason: f.toString());
    }
  });
}
