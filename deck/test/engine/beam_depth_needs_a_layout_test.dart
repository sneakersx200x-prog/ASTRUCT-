// A depth is measured to the centre of a bar, so a section whose bars do not
// lay out has no depth.
//
// `beamLayerDepthMm` answered `depth - cover` when the layout could not be
// counted - a depth with no bar and no link inside it, 8 mm deeper than the
// truth on a phi16 - and the design loop took it and designed the section on
// it. The row then carried a depth no bar on the drawing sits at.
//
// The three numbers below are the rule, not a sample: to the centre of the bar
// in one row, to the centroid of two rows, and nothing at all when there is no
// row to measure to.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/bar_schedule.dart';

void main() {
  test('a layout that could not be counted has no depth', () {
    const BeamBarLayout none = BeamBarLayout.uncounted(
      'a 100 mm web leaves no clear width inside 25 mm of cover and an 8 mm '
      'link, so no bar fits',
    );
    expect(none.counted, isFalse);
    expect(
      beamLayerDepthMm(depthMm: 500, coverMm: 25, layout: none),
      isNull,
      reason: 'a section with no bar in it has no depth to the bar centre, and '
          'depth - cover is a depth nobody drew',
    );
  });

  test('one row is measured to the centre of its bar', () {
    final BeamBarLayout one = beamBarLayout(
      requiredMm2: 600,
      widthMm: 250,
      coverMm: 25,
      stirrupMm: 8,
      sheetMm: <double>[16],
      nominalMaxAggMm: 20,
    );
    expect(one.counted, isTrue);
    expect(one.rows, 1);
    // 500 - 25 - 8 - 16/2.
    expect(beamLayerDepthMm(depthMm: 500, coverMm: 25, layout: one), 459.0);
  });

  test('two rows are measured to the centroid of the bars', () {
    final BeamBarLayout two = beamBarLayout(
      requiredMm2: 2400,
      widthMm: 250,
      coverMm: 25,
      stirrupMm: 8,
      sheetMm: <double>[16],
      nominalMaxAggMm: 20,
    );
    expect(two.counted, isTrue);
    expect(two.rows, 2);
    final double? d = beamLayerDepthMm(depthMm: 500, coverMm: 25, layout: two);
    expect(d, isNotNull);
    // Below the one-row depth and above the depth to the second row's own
    // centre: the centroid of the count sits between the two rows.
    expect(d!, lessThan(459.0));
    expect(d, greaterThan(500 - (25 + 8 + 16 + 24 + 16 / 2)));
  });
}
