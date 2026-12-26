import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/circular_column.dart';

CircularColumnInput column({
  double diameter = 600,
  double clearHeight = 3000,
  double cover = 40,
  double barDia = 16,
  double linkDia = 8,
  int bars = 8,
  double linkSpacing = 200,
  double pu = 2000,
  double mx = 100,
  double my = 60,
  double fcu = 30,
  double fy = 400,
  bool? braced = true,
}) => CircularColumnInput(
  diameterMm: diameter,
  clearHeightMm: clearHeight,
  coverMm: cover,
  barDiaMm: barDia,
  linkDiaMm: linkDia,
  bars: bars,
  linkSpacingMm: linkSpacing,
  puKn: pu,
  mxKnm: mx,
  myKnm: my,
  fcu: fcu,
  fy: fy,
  braced: braced,
);

void main() {
  test('a full circle is the whole area with no centroid offset', () {
    final (area, centroid) = circularSegment(300, 600);
    expect(area, closeTo(math.pi * 300 * 300, 1));
    expect(centroid, closeTo(0, 0.5));
  });

  test('a half circle puts its centroid at 4R/3pi', () {
    final (area, centroid) = circularSegment(300, 300);
    expect(area, closeTo(math.pi * 300 * 300 / 2, 1));
    expect(centroid, closeTo(4 * 300 / (3 * math.pi), 0.5));
  });

  test('a symmetric section carries the same moment in all twelve directions', () {
    final result = circularColumnDesign(column(bars: 8));
    expect(result.directions, hasLength(12));
    final values = result.directions.map((d) => d.capacityKnm).toList();
    expect(
      values.every((v) => v != null),
      isTrue,
      reason: 'every direction computed',
    );
    final hi = values.cast<double>().reduce(math.max);
    final lo = values.cast<double>().reduce(math.min);
    // A symmetric ring of bars is symmetric: the twelve directions differ only
    // by the arithmetic, never by the section.
    expect(hi / lo, lessThan(1.01));
  });

  test('the moment capacity falls as the axial rises', () {
    final light = circularColumnDesign(column(pu: 800)).capacityKnm!;
    final heavy = circularColumnDesign(column(pu: 3000)).capacityKnm!;
    expect(heavy, lessThan(light));
  });

  test('fewer than six bars fails the clause the sheet cites', () {
    final result = circularColumnDesign(column(bars: 4));
    final check = result.checks.firstWhere((c) => c.name == 'bars');
    expect(check.state, CircularState.fail);
  });

  test('an unknown bracing is not computed, never the braced limit', () {
    final result = circularColumnDesign(column(braced: null));
    final check = result.checks.firstWhere((c) => c.name == 'slenderness');
    expect(check.state, CircularState.notComputed);
    expect(result.slendernessLimit, isNull);
  });

  test('lambda_D over 12 fails a braced column', () {
    final result = circularColumnDesign(
      column(clearHeight: 8000, diameter: 600),
    );
    final check = result.checks.firstWhere((c) => c.name == 'slenderness');
    expect(check.value!, closeTo(13.333, 0.01));
    expect(check.state, CircularState.fail);
  });

  test(
    'no grade means no capacity, and it says so instead of printing a number',
    () {
      final result = circularColumnDesign(column(fcu: 0));
      expect(result.directions, isEmpty);
      expect(result.capacityKnm, isNull);
      final check = result.checks.firstWhere(
        (c) => c.name == 'section capacity',
      );
      expect(check.state, CircularState.notComputed);
    },
  );

  test('the demand is the two moments, not one of them', () {
    final result = circularColumnDesign(column(mx: 300, my: 400));
    expect(result.demandKnm, closeTo(500, 0.001));
  });

  test(
    'the capacity row measures the demand against the capacity, in that order',
    () {
      final result = circularColumnDesign(column());
      final check = result.checks.firstWhere(
        (c) => c.name == 'section capacity',
      );
      expect(check.value, closeTo(result.demandKnm, 1e-9));
      expect(check.limit, closeTo(result.capacityKnm!, 1e-9));
      expect(check.state, CircularState.pass);
    },
  );

  test('a demand above the capacity fails, and the row still measures demand first', () {
    final result = circularColumnDesign(
      column(diameter: 400, bars: 8, barDia: 16, pu: 500, mx: 150, my: 200),
    );
    final check = result.checks.firstWhere((c) => c.name == 'section capacity');
    expect(check.value, closeTo(250, 1e-9));
    expect(check.limit, lessThan(250));
    expect(check.state, CircularState.fail);
  });
}
