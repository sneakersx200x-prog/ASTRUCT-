// The bar schedule's layer count, on the cover the beam was designed with.
//
// The schedule computed layers on a 25 mm cover written into the call, while the
// beam beside it was designed on the cover the engineer typed. At a 40 mm cover
// (exposure class 3) that is 30 mm of clear width the schedule was giving itself
// for free, and a group that needs two layers read as one - "it fits" over bars
// that do not.
//
// The cover now comes from the design (`r.coverMm`), and a group with no room
// for a single bar is named in the row instead of returning an empty note.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/schedule/schedule_engine.dart';

void main() {
  test('the same five top bars need one layer at a 25 mm cover and two at 40', () {
    // 250 web, 8 mm links: clear width is 250 - 2c - 16.
    //   c = 25 -> 184 mm, 5 T16 at a 25 mm gap fit one layer;
    //   c = 40 -> 154 mm, four fit, so five need two.
    expect(
      layersInWeb(
        widthMm: 250,
        coverMm: 25,
        stirrupMm: 8,
        groups: const [(5, 16.0)],
      ),
      1,
    );
    expect(
      layersInWeb(
        widthMm: 250,
        coverMm: 40,
        stirrupMm: 8,
        groups: const [(5, 16.0)],
      ),
      2,
    );
  });

  test('both groups in the top zone are counted together', () {
    // 4 T12 continuous plus 2 T16 extra is six bars in the zone, not two groups
    // of four and two: at a 40 mm cover four fit a layer, so six take two.
    expect(
      layersInWeb(
        widthMm: 250,
        coverMm: 40,
        stirrupMm: 8,
        groups: const [(4, 12.0), (2, 16.0)],
      ),
      2,
    );
  });

  test('a cover that leaves no clear width asks for no layer, and is not a pass', () {
    expect(
      layersInWeb(
        widthMm: 60,
        coverMm: 25,
        stirrupMm: 8,
        groups: const [(2, 16.0)],
      ),
      0,
    );
  });

  test('an empty zone has no layers rather than a division by zero', () {
    expect(
      layersInWeb(
        widthMm: 250,
        coverMm: 25,
        stirrupMm: 8,
        groups: const [(0, 16.0)],
      ),
      0,
    );
  });
}
