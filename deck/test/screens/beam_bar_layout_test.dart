// The page and the schedule draw the same bars.
//
// The beam page used to divide the steel area by one bar's area and print the
// diameter from the inputs. When the schedule could not lay that diameter out
// it moved up one size and said why; the page kept the old diameter and a count
// the layout never produced. Two numbers for one fact, and the one on screen
// was the wrong one.
//
// The case below is the only one that shows it: a 250 x 500 beam whose sheet
// diameter does not stand in two rows. Every happy-path fixture passes with the
// old division, which is why this defect lived.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/screens/beams/beams_screen.dart';

void main() {
  test('a sheet diameter that does not fit is drawn at the diameter that does',
      () {
    final layout = beamLayoutsFor(
      widthMm: 250,
      coverMm: 25,
      stirrupMm: 8,
      aggregateMm: 20,
      bottomBarMm: 16,
      topBarMm: 16,
      // 9Ø16: four stand in the row, so nine need three rows and a beam
      // carries two. The layout moves up a size; the page used to print Ø16.
      asPosMm2: 9 * 3.141592653589793 * 16 * 16 / 4,
      asNegMm2: 3 * 3.141592653589793 * 16 * 16 / 4,
      asMinMm2: 2 * 3.141592653589793 * 16 * 16 / 4,
    );

    expect(layout.bottom.counted, isTrue,
        reason: 'the fixture has to be a beam the layout can carry');
    expect(
      layout.bottom.diameterMm,
      isNot(16),
      reason: 'nine Ø16 do not stand in two rows of a 250 mm web, so the '
          'diameter the page draws is not the one the inputs name',
    );
    expect(
      layout.bottom.escalated,
      isNotNull,
      reason: 'the change of diameter carries its reason, and the page prints '
          'it under the drawing',
    );
    // The count is the laid-out one: the bars of the diameter it chose.
    final double one = 3.141592653589793 *
        layout.bottom.diameterMm *
        layout.bottom.diameterMm /
        4;
    expect(layout.bottom.count, (9 * 3.141592653589793 * 16 * 16 / 4 / one).ceil(),
        reason: 'the count follows the diameter that was drawn');
  });

  test('a beam the sheet diameter fits keeps the sheet diameter', () {
    final layout = beamLayoutsFor(
      widthMm: 250,
      coverMm: 25,
      stirrupMm: 8,
      aggregateMm: 20,
      bottomBarMm: 16,
      topBarMm: 16,
      asPosMm2: 3 * 3.141592653589793 * 16 * 16 / 4,
      asNegMm2: 2 * 3.141592653589793 * 16 * 16 / 4,
      asMinMm2: 2 * 3.141592653589793 * 16 * 16 / 4,
    );
    expect(layout.bottom.diameterMm, 16,
        reason: 'nothing escalated, so the page draws what the sheet names');
    expect(layout.bottom.escalated, isNull);
  });
}
