// A table cell that carries a drawing.
//
// The table knows a cell can hold prims and nothing about what they draw: a bar
// shape, a bolt, a weld symbol. The shape is given in the cell's own frame, so
// it goes where the cell goes - when a row is inserted, when the table grows,
// and when the table is split over two sheets.
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'package:flutter_test/flutter_test.dart';

const List<ScheduleColumn> _columns = <ScheduleColumn>[
  ScheduleColumn('MARK', 20),
  ScheduleColumn('SHAPE', 30),
];

/// One polyline, the way a bent bar arrives: three legs in one entity.
List<Prim> _shape() => <Prim>[
      Prim.line(
        layer: LayerCatalog.mainSteel,
        weightMm: 0.25,
        lineType: LineType.continuous,
        pts: const <Pt>[Pt(0, 0), Pt(10, 0), Pt(10, 4), Pt(20, 4)],
      ),
    ];

ScheduleTable _table(Map<(int, int), ScheduleCell> cells) => ScheduleTable(
      title: 'BAR SCHEDULE',
      columns: _columns,
      rows: <List<String>>[
        <String>['B1', ''],
        <String>['B2', ''],
      ],
      scaleDenominator: 20,
      rowHeightMm: 7,
      cells: cells,
    );

void main() {
  test('a drawing cell puts its prims in the cell it names', () {
    final PlateView view = _table(<(int, int), ScheduleCell>{
      (0, 1): ScheduleCell.of(ScheduleDrawing(prims: _shape())),
    }).view();

    final List<Poly> polys =
        view.view.entities.whereType<Poly>().toList();
    // One polyline in, one polyline out: a bent bar is one bar, not four
    // segments that happen to touch.
    final Poly drawn = polys.last;
    expect(drawn.points.length, 4);
    // It sits in the second column: past the first column's 20 mm at 1:20.
    for (final Pt p in drawn.points) {
      expect(p.x, greaterThan(20 * 20));
      expect(p.x, lessThan(50 * 20));
    }
  });

  test('the drawing moves with its row, and does not stay on the paper', () {
    double topY(int row) {
      final PlateView v = _table(<(int, int), ScheduleCell>{
        (row, 1): ScheduleCell.of(ScheduleDrawing(prims: _shape())),
      }).view();
      return v.view.entities.whereType<Poly>().last.points.first.y;
    }

    final double first = topY(0);
    final double second = topY(1);
    // One row lower is one row height lower, in model millimetres.
    expect(first - second, closeTo(7 * 20, 1e-6));
  });

  test('a cell without a drawing still prints its own words', () {
    final PlateView view = _table(<(int, int), ScheduleCell>{
      (0, 0): const ScheduleCell.text('B1 revised'),
    }).view();
    final List<String> words = <String>[
      for (final Ent e in view.view.entities)
        if (e is Txt) e.text,
    ];
    expect(words, contains('B1 revised'));
    expect(words, contains('B2'));
  });

  test('a bar with no role says so instead of printing nothing', () {
    const BarRow known = BarRow(
      mark: '1',
      diameterMm: 16,
      count: 4,
      cutLengthMm: 5200,
      shape: 'L',
      bends: 1,
      element: 'B1',
      role: 'رئيسي',
    );
    const BarRow unknown = BarRow(
      mark: '2',
      diameterMm: 12,
      count: 6,
      cutLengthMm: 2400,
      shape: 'U',
      bends: 2,
      element: 'S1',
    );
    expect(known.role, 'رئيسي');
    expect(unknown.role, isNull,
        reason: 'nobody said what the bar does, and null says exactly that');
  });
}
