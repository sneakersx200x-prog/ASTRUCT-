// The storey bands the wind needs, from the building's own geometry.
//
// `windStoreyForcesKN` takes a band per storey and nothing built one, so the
// function had no caller and the wind never reached a frame. The band is a
// loading area, not a choice: half the storey and half the one above it, the
// roof half of its own, and the wall below the ground storey's mid-height
// carried by the foundation rather than by the frame.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/wind_case.dart';

void main() {
  test('three equal storeys: the bands sum to H less half the ground storey',
      () {
    const heights = [3.0, 3.0, 3.0];
    final t = tributaryHeights(heights);
    expect(t, [3.0, 3.0, 1.5]);
    // 9.0 is the building; the ground storey's lower half is the foundation's.
    expect(t.reduce((a, b) => a + b), closeTo(9.0 - 1.5, 1e-12));
    // The roof band has no storey above it and takes half of its own.
    expect(t.last, closeTo(heights.last / 2, 1e-12));
  });

  test('unequal storeys: the sum follows the same rule', () {
    const heights = [4.5, 3.0, 3.0, 2.5];
    final t = tributaryHeights(heights);
    expect(t, [3.75, 3.0, 2.75, 1.25]);
    expect(
      t.reduce((a, b) => a + b),
      closeTo(heights.reduce((a, b) => a + b) - heights.first / 2, 1e-12),
    );
  });

  test('the bands carry the model levels and the plan faces', () {
    const heights = [3.0, 3.0, 3.0];
    final bands = storeyBandsFor(
      storeyHeightsM: heights,
      widthAcrossWindM: 12.0,
      depthAlongWindM: 18.0,
    );
    expect(bands.length, 3);
    expect(bands.map((b) => b.levelM).toList(), [3.0, 6.0, 9.0]);
    expect(bands.map((b) => b.index).toList(), [1, 2, 3]);
    expect(bands.every((b) => b.widthAcrossWindM == 12.0), isTrue);
    expect(bands.every((b) => b.depthAlongWindM == 18.0), isTrue);
    // The windward area is the width across the wind times the band's height.
    final area = bands.fold(0.0, (a, b) => a + b.mainFaceAreaM2);
    expect(area, closeTo(12.0 * 7.5, 1e-12));
  });

  test('an empty building has no bands, and does not invent one', () {
    expect(tributaryHeights(const []), isEmpty);
    expect(
      storeyBandsFor(
        storeyHeightsM: const [],
        widthAcrossWindM: 10,
        depthAlongWindM: 10,
      ),
      isEmpty,
    );
  });
}
