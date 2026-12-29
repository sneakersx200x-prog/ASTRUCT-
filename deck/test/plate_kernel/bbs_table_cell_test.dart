import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plate_kernel/claude/bar_schedule_table.dart';
import 'package:astruct/plate_kernel/src/bbs/bbs_from_kernel.dart';
import 'package:astruct/plate_kernel/src/bbs/bbs_shape_index.dart';
import 'package:astruct/plate_kernel/src/entity.dart';
import 'package:astruct/plate_kernel/src/geom.dart';

BarRow _row(String mark, String shape, {String? role}) => BarRow(
      mark: mark,
      diameterMm: 16,
      count: 8,
      cutLengthMm: 4000,
      shape: shape,
      bends: 2,
      element: 'S1',
      role: role,
    );

const double _colMm = 24;
const double _boxW = 24, _boxH = 8;

BarScheduleTable _table(List<BarRow> rows, BarShapeIndex index) =>
    BarScheduleTable(
      rows: rows,
      title: 'BAR SCHEDULE',
      drawingColumnMm: _colMm,
      drawingHeader: 'SKETCH',
      drawingBoxMm: (widthMm: _boxW, heightMm: _boxH),
      drawingOf: (row) => sketchPrimsForRow(row, index,
          widthMm: _boxW, heightMm: _boxH),
    );

List<Poly> _sketches(BarScheduleTable t) => t
    .entities(at: const Pt(0, 0))
    .whereType<Poly>()
    .where((p) => p.layer == 'rebar')
    .toList();

// The drawing cell of the kernel's own table: my prims, placed by their code.
void main() {
  final index = BarShapeIndex.fromDetailing(
    const [
      BarShapeSource(
          mark: '1', shape: 'crank', breakdown: '639 + 2722 + 639 + 2 x 6.3'),
    ],
    slopeDeg: 30,
  );

  test('a sketch lands inside the drawing column of its own row', () {
    final t = _table([_row('1', 'crank', role: 'رئيسي')], index);
    final polys = _sketches(t);
    expect(polys.length, 1, reason: 'one bar, one polyline');
    final poly = polys.single;
    // ignore: avoid_print
    print('CELL table ${t.widthMm.toStringAsFixed(2)}x'
        '${t.heightMm.toStringAsFixed(2)} poly '
        '${poly.points.map((p) => "(${p.x.toStringAsFixed(2)},"
            "${p.y.toStringAsFixed(2)})").join(" ")}');
    final x0 = t.widthMm - _colMm;
    for (final p in poly.points) {
      expect(p.x, inInclusiveRange(x0 - 1e-6, t.widthMm + 1e-6));
      expect(p.y, inInclusiveRange(-t.heightMm - 1e-6, 1e-6));
    }
  });

  test('the sketch moves with its row, not with the paper', () {
    final one = _sketches(_table([_row('1', 'crank')], index)).single;
    final two = _sketches(
            _table([_row('9', 'straight'), _row('1', 'crank')], index))
        .last;
    final dropped = one.points.first.y - two.points.first.y;
    // ignore: avoid_print
    print('CELL row band ${_table([_row('1', 'crank')], index).rowBandMm
        .toStringAsFixed(2)} mm, the sketch dropped '
        '${dropped.toStringAsFixed(2)} mm');
    expect(dropped, closeTo(_table([_row('1', 'crank')], index).rowBandMm, 1e-6));
  });

  test('a row the data does not cover draws nothing, and the row stays', () {
    final t = _table([_row('1', 'crank'), _row('2', 'two cranks')], index);
    expect(_sketches(t).length, 1);
    expect(t.heightMm, greaterThan(0));
    // ignore: avoid_print
    print('CELL rows 2, sketches ${_sketches(t).length}, height '
        '${t.heightMm.toStringAsFixed(2)} mm');
  });

  test('the role travels from the kernel row into the CSV', () {
    final csv = bbsCsvFromKernel([_row('1', 'crank', role: 'رئيسي')]);
    // ignore: avoid_print
    print('CELL ${csv.trim().split('\n')[1]}');
    expect(csv.contains(',رئيسي,'), isTrue);
  });
}
