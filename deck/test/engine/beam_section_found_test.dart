// sectionFound: a beam section either exists or it does not.
//
// The property used to be `shearOk => stirrupSpacingMm >= 75`, a check that
// compared the chosen stirrup spacing against a minimum the design itself had
// already satisfied - it could not fail for any beam the engine produced, so
// every caller that read it as "this section is fine" was reading a verdict
// that was never computed.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import '../fixtures/cover_fixture.dart';

BeamDesign _beam({required double spanM}) {
  final result = ContinuousBeam([
    BeamSpan(lengthM: spanM, wKnm: 30.0),
    BeamSpan(lengthM: spanM, wKnm: 30.0),
  ]).solve();
  return designBeamLine(result, const BeamDesignInputs(coverMm: testCoverMm, fcu: 30, fy: 400));
}

void main() {
  test('a designed beam has a section, and the property says so', () {
    final d = _beam(spanM: 6.0);
    expect(d.depthMm, greaterThan(0));
    expect(d.sectionFound, isTrue);
    expect(d.sectionFound, d.depthMm > 0);
  });

  test('the property tracks depth, not the stirrup spacing', () {
    // Two beams whose shear designs differ, so their stirrup spacings differ:
    // the old `shearOk` moved with the spacing, the new property does not.
    final short = _beam(spanM: 4.0);
    final long = _beam(spanM: 7.0);
    expect(short.sectionFound, isTrue);
    expect(long.sectionFound, isTrue);
    expect(short.sectionFound, short.depthMm > 0);
    expect(long.sectionFound, long.depthMm > 0);
  });
}
