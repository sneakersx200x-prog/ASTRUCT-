// The spacing the sheet prints is a whole number of millimetres, and it is
// rounded down, never to nearest.
//
// The engine's requirement is a real number - 150.6 mm is a spacing - but the
// row, the schedule, the plan and the section painter all print it with
// toStringAsFixed(0) or round(), which turns 150.6 into 151: a detail 0.4 mm
// wider than the one the shear was checked at. Rounding down costs a few links
// and cannot make the row claim a capacity it does not have.
//
// The case is found, not invented: the beam is swept over a shear override until
// the requirement lands on a fraction at or above half, and then the row must
// carry the floor of that requirement rather than the nearest whole number.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/results/check.dart';
import '../fixtures/cover_fixture.dart';

BeamDesign _beam({double? shearKn}) => designBeamLine(
  ContinuousBeam(<BeamSpan>[const BeamSpan(lengthM: 6, wKnm: 40)]).solve(),
  BeamDesignInputs(
    coverMm: testCoverMm,
    fcu: 30,
    fy: 420,
    widthMm: 300,
    shearOverrideKN: shearKn,
  ),
)!;

void main() {
  test('a requirement with a fraction at or above half is printed as its '
      'floor, not rounded up', () {
    var checked = 0;
    for (var kn = 60.0; kn <= 400.0; kn += 0.5) {
      final BeamDesign b = _beam(shearKn: kn);
      final BeamResult? r = b.result;
      if (r == null || r.sSupport == null) continue;
      if (r.q <= r.qcu) continue;
      // The engine's own requirement, as the row carries it: sCalc is the
      // spacing the shear asks for, before the maximum and the compression-tie
      // limit are applied.
      final double req = r.sCalc;
      if (req >= r.sMax) continue;
      final double frac = req - req.floorToDouble();
      if (frac < 0.5) continue;
      checked++;
      // The row cannot carry a spacing wider than the one it was checked at.
      expect(r.sSupport!, lessThanOrEqualTo(req),
          reason: 'V $kn: the row prints ${r.sSupport} for a $req mm '
              'requirement');
      expect(r.sSupport!, closeTo(req.floorToDouble(), 1e-9),
          reason: 'V $kn: the requirement is $req, so the row carries '
              '${req.floorToDouble()}, not ${r.sSupport}');
      // And what every printer shows is that same number.
      expect(r.sSupport!.toStringAsFixed(0), req.floorToDouble().toStringAsFixed(0),
          reason: 'V $kn');
    }
    expect(checked, greaterThan(0),
        reason: 'the sweep has to find at least one requirement whose '
            'fraction is at or above half, or it proves nothing');
  });

  test('the row never carries more than the maximum, nor less than 50', () {
    for (var kn = 20.0; kn <= 400.0; kn += 10) {
      final BeamResult? r = _beam(shearKn: kn).result;
      if (r == null || r.sSupport == null) continue;
      expect(r.sSupport!, lessThanOrEqualTo(r.sMax));
      expect(r.sSupport!, greaterThanOrEqualTo(50));
    }
  });
}
