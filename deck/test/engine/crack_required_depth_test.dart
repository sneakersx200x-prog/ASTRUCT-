// What suffices, computed: a beam whose crack width is over the limit names the
// least depth at which the same check passes.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_crack.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;

void main() {
  test('a failing section names a depth that actually passes', () {
    // A shallow beam carrying a moment a deeper one would take: the width comes
    // out over 0.20 mm, which is section 2's limit.
    const double b = 250, h = 300, cover = 30, bar = 16;
    const int count = 3;
    const double moment = 90;
    final BeamCrackResult at300 = beamCrack(
      bMm: b,
      hMm: h,
      coverMm: cover,
      barDiaMm: bar,
      barCount: count,
      fcu: 30,
      fy: 420,
      serviceMomentKnm: moment,
      section: ExposureSection.second,
    );
    expect(at300.computed, isTrue);
    expect(at300.width!.passes, isFalse, reason: 'the fixture must fail');

    final double? needed = crackRequiredDepthMm(
      bMm: b,
      startDepthMm: h,
      coverMm: cover,
      barDiaMm: bar,
      barCount: count,
      fcu: 30,
      fy: 420,
      serviceMomentKnm: moment,
      section: ExposureSection.second,
    );
    expect(needed, isNotNull);
    expect(needed! > h, isTrue);
    final BeamCrackResult there = beamCrack(
      bMm: b,
      hMm: needed,
      coverMm: cover,
      barDiaMm: bar,
      barCount: count,
      fcu: 30,
      fy: 420,
      serviceMomentKnm: moment,
      section: ExposureSection.second,
    );
    expect(there.width!.passes, isTrue,
        reason: 'the depth it names is the depth that passes');
  });

  test('no section, no number: the refusal is not a depth', () {
    expect(
      crackRequiredDepthMm(
        bMm: 250,
        startDepthMm: 300,
        coverMm: 30,
        barDiaMm: 16,
        barCount: 3,
        fcu: 30,
        fy: 420,
        serviceMomentKnm: 90,
        section: null,
      ),
      isNull,
    );
  });
}
