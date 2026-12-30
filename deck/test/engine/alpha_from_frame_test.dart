// Eq [6-35] at a joint, from the members the model holds.
//
// The end-case table maps case 1 to α = 1 and case 4 to α = 10, and returns
// null for cases 2 and 3: those are joints whose stiffness is the frame's own
// ratio, and a number there would be a joint nobody measured. This is that
// number, computed from the two sections and the two lengths that meet.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/effective_length.dart';

void main() {
  test('a joint stiffer than its beams gives a ratio above one', () {
    // A 500 x 500 column over a 3 m storey, against one 250 x 600 beam over
    // 6 m: the ratio is 2.31, inside the page's 1..10, so it is the frame's
    // number and not a bound.
    final double columnI = 500 * 500 * 500 * 500 / 12;
    final double beamI = 250 * 600 * 600 * 600 / 12;
    final double? alpha = alphaAtJoint(
      columnInertiaMm4: columnI,
      columnHeightMm: 3000,
      beams: <BeamAtJoint>[BeamAtJoint(inertiaMm4: beamI, spanMm: 6000)],
    );
    final double expected = (columnI / 3000) / (beamI / 6000);
    expect(alpha, closeTo(expected.clamp(1.0, 10.0), 1e-9));
    expect(alpha, greaterThan(1.0));
  });

  test('two beams meeting the joint halve the ratio, and it is the sum', () {
    final double columnI = 500 * 500 * 500 * 500 / 12;
    final double beamI = 250 * 600 * 600 * 600 / 12;
    final double? one = alphaAtJoint(
      columnInertiaMm4: columnI,
      columnHeightMm: 3000,
      beams: <BeamAtJoint>[BeamAtJoint(inertiaMm4: beamI, spanMm: 6000)],
    );
    final double? two = alphaAtJoint(
      columnInertiaMm4: columnI,
      columnHeightMm: 3000,
      beams: <BeamAtJoint>[
        BeamAtJoint(inertiaMm4: beamI, spanMm: 6000),
        BeamAtJoint(inertiaMm4: beamI, spanMm: 6000),
      ],
    );
    expect(two, closeTo(one! / 2, 1e-9));
  });

  test('the page bounds the ratio, and a joint with no beam has none', () {
    final double columnI = 900 * 900 * 900 * 900 / 12;
    final double thinBeam = 200 * 400 * 400 * 400 / 12;
    // A column far stiffer than its beam: the ratio runs past the page's 10.
    expect(
      alphaAtJoint(
        columnInertiaMm4: columnI,
        columnHeightMm: 3000,
        beams: <BeamAtJoint>[BeamAtJoint(inertiaMm4: thinBeam, spanMm: 8000)],
      ),
      10,
    );
    // A footing not designed for moment is the page's own 10, whatever the
    // frame says.
    expect(
      alphaAtJoint(
        columnInertiaMm4: columnI,
        columnHeightMm: 3000,
        beams: <BeamAtJoint>[BeamAtJoint(inertiaMm4: thinBeam, spanMm: 8000)],
        columnDesignedForMoment: false,
      ),
      10,
    );
    // No beam: nothing to divide by, and the caller takes the cap.
    expect(
      alphaAtJoint(
        columnInertiaMm4: columnI,
        columnHeightMm: 3000,
        beams: const <BeamAtJoint>[],
      ),
      isNull,
    );
  });
}
