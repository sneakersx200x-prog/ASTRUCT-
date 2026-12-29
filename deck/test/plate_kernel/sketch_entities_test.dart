import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plate_kernel/src/bbs/shape_sketch.dart';
import 'package:astruct/plate_kernel/src/bbs/sketch_entities.dart';
import 'package:astruct/plate_kernel/src/entity.dart';
import 'package:astruct/plate_kernel/src/geom.dart';

// The sketch goes onto the plate as one bar, at the place the schedule gives it.
void main() {
  test('the sketch lands as one polyline at the origin it was given', () {
    final shape = shapeFromDetailing(
      shape: 'crank',
      breakdown: '639 + 2722 + 639 + 2 x 6.3',
      slopeDeg: 30,
    )!;
    final sketch = sketchBar(shape, widthMm: 12, heightMm: 5).sketch!;
    final ents = sketchEntities(sketch, origin: const Pt(100, 50));
    expect(ents.length, 1);
    final poly = ents.single as Poly;
    // ignore: avoid_print
    print('PLATE ${poly.points.map((p) => "(${p.x.toStringAsFixed(2)},"
        "${p.y.toStringAsFixed(2)})").join(" ")} layer ${poly.layer}');
    expect(poly.kind, EntityKind.poly);
    expect(poly.points.length, 4);
    expect(poly.points.first.x, closeTo(100, 1e-9));
    expect(poly.points.first.y, closeTo(50.25, 0.01));
    expect(poly.layer, 'rebar');
    // The sketch stays inside its box: nothing is drawn outside the cell.
    for (final p in poly.points) {
      expect(p.x, inInclusiveRange(100, 112));
      expect(p.y, inInclusiveRange(50, 55));
    }
  });

  test('a bar that could not be drawn emits nothing', () {
    final ents = sketchEntities(
        sketchBar(const BarShape(legsMm: [], turnsDeg: []),
                widthMm: 10, heightMm: 3)
            .sketch ??
            const ShapeSketch(
                points: [], widthMm: 0, heightMm: 0, mmPerMm: 1),
        origin: Pt.zero);
    expect(ents, isEmpty);
  });
}
