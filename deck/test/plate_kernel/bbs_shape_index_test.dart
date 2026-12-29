import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plate_kernel/claude/bar_schedule_table.dart';
import 'package:astruct/plate_kernel/src/bbs/bbs_shape_index.dart';
import 'package:astruct/plate_kernel/src/entity.dart';

BarRow _row(String mark, String shape) => BarRow(
      mark: mark,
      diameterMm: 16,
      count: 8,
      cutLengthMm: 4000,
      shape: shape,
      bends: 2,
      element: 'S1',
    );

// The drawing cell asks the index for a mark's prims; the index holds what the
// detailing engine already worked out.
void main() {
  test('a mark the detailing data covers draws one polyline in the cell box', () {
    final index = BarShapeIndex.fromDetailing(
      const [
        BarShapeSource(
            mark: '1', shape: 'crank', breakdown: '639 + 2722 + 639 + 2 x 6.3'),
      ],
      slopeDeg: 30,
    );
    final prims = sketchPrimsFor(1, index,
        widthMm: 24, heightMm: 8);
    expect(prims.length, 1);
    final poly = prims.single as Poly;
    // ignore: avoid_print
    print('CELL ${poly.points.map((p) => "(${p.x.toStringAsFixed(2)},"
        "${p.y.toStringAsFixed(2)})").join(" ")}');
    for (final p in poly.points) {
      expect(p.x, inInclusiveRange(0, 24));
      expect(p.y, inInclusiveRange(0, 8));
    }
  });

  test('a mark the data does not cover says what is missing', () {
    final index = BarShapeIndex.fromDetailing(const [], slopeDeg: 30);
    expect(
        sketchPrimsFor(2, index, widthMm: 24, heightMm: 8),
        isEmpty);
    // ignore: avoid_print
    print('CELL problem ${index.problemFor(2)}');
    expect(index.problemFor(2), contains('detailing data'));
  });
}
