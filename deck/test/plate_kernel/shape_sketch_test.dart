import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/plate_kernel/src/bbs/shape_sketch.dart';

// The plate draws the bar; it does not print a shape number. Table 4-7 on
// p.4-52 is the correction factor alpha for the bar end, not a shape library.
void main() {
  test('a crank bar is drawn with the engine\'s own legs and slope', () {
    final shape = shapeFromDetailing(
      shape: 'crank',
      breakdown: '639 + 2722 + 639 + 2 x 6.3',
      slopeDeg: 30,
    );
    expect(shape, isNotNull);
    // ignore: avoid_print
    print('SKETCH legs ${shape!.legsMm} turns ${shape.turnsDeg}');
    expect(shape.legsMm, [639, 2722, 639],
        reason: '2 x 6.3 is a bend allowance, not a leg');
    expect(shape.turnsDeg, [30, -30]);

    final r = sketchBar(shape, widthMm: 12, heightMm: 5);
    expect(r.hasSketch, isTrue);
    final pts = r.sketch!.points;
    // ignore: avoid_print
    print('SKETCH points ${pts.map((p) => "(${p.x.toStringAsFixed(2)},"
        "${p.y.toStringAsFixed(2)})").join(" ")} scale '
        '${r.sketch!.mmPerMm.toStringAsFixed(4)}');
    expect(pts.length, 4);
    // The two end legs are level - each one is horizontal - and the bar climbs
    // between them: that is a crank, not a bar that comes back down.
    expect(pts[0].y, closeTo(pts[1].y, 1e-9), reason: 'the bottom leg is level');
    expect(pts[2].y, closeTo(pts[3].y, 1e-9), reason: 'the top leg is level');
    expect(pts[2].y, greaterThan(pts[0].y), reason: 'the bar climbs');
  });

  test('a straight bar is one leg and no turns', () {
    final shape = shapeFromDetailing(
        shape: 'straight', breakdown: '4200', slopeDeg: 30);
    expect(shape!.turnsDeg, isEmpty);
    final r = sketchBar(shape, widthMm: 10, heightMm: 3);
    // ignore: avoid_print
    print('SKETCH straight ${r.sketch!.points.length} points');
    expect(r.sketch!.points.length, 2);
  });

  test('a bar with no legs in the data says so - it is not a code problem', () {
    final shape = shapeFromDetailing(
        shape: 'crank', breakdown: null, slopeDeg: 30);
    expect(shape, isNull);
    final r = sketchBar(
        const BarShape(legsMm: [], turnsDeg: []),
        widthMm: 10,
        heightMm: 3);
    expect(r.hasSketch, isFalse);
    // ignore: avoid_print
    print('SKETCH problem ${r.problem}');
    expect(r.problem!.reason.contains('detailing data'), isTrue);
    expect(r.problem!.reason.contains('no code reference'), isFalse);
  });

  test('the angles are not changed to make the bar fit', () {
    final shape = BarShape(legsMm: const [1000, 1000], turnsDeg: const [90]);
    final r = sketchBar(shape, widthMm: 8, heightMm: 8).sketch!;
    final a = r.points[0], b = r.points[1], c = r.points[2];
    final ab = (b - a), bc = (c - b);
    final cos = (ab.x * bc.x + ab.y * bc.y) / (ab.length * bc.length);
    // ignore: avoid_print
    print('SKETCH turn drawn ${(cos).toStringAsFixed(6)} (0 is a right angle)');
    expect(cos, closeTo(0, 1e-9));
  });
}
