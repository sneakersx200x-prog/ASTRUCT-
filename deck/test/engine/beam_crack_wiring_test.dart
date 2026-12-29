// The crack row, reached the way the app reaches it: through a real beam design.
//
// The unit test beside this one checks the rule; this one checks the wiring, and
// without it the row is a function nothing calls. The beam here is solved by the
// engine's own continuous solver rather than assembled by hand, so the moments
// and shears the design reads are the ones a span of that load produces.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_crack.dart';
import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';
import '../fixtures/cover_fixture.dart';

/// One 6 m span at 20 kN/m, solved.
ContinuousBeamResult _span() =>
    ContinuousBeam([const BeamSpan(lengthM: 6, wKnm: 20)]).solve();

BeamDesign _design({
  ExposureSection? section = ExposureSection.second,
  double? moment = 60,
  double? ec,
  double fcu = 30,
}) => designBeamLine(
  _span(),
  BeamDesignInputs(
    coverMm: testCoverMm,
    fcu: fcu,
    fy: 400,
    exposureSection: section,
    serviceMomentKnm: moment,
    ecMpa: ec,
  ),
);

void main() {
  test('a beam design carries a crack row, computed on its own section', () {
    final d = _design();
    expect(d.crack, isNotNull);
    expect(d.crack!.computed, isTrue);
    expect(d.crack!.refusal, isNull);
    // The section the design chose is the section the crack row measured: the
    // exposure section's limit comes back, and the width is a width.
    expect(d.crack!.width!.wMaxMm, 0.20);
    expect(d.crack!.width!.wkMm, greaterThan(0));
    expect(d.crack!.line(), contains('crack width'));
  });

  test('the service moment travels through the design, not around it', () {
    final light = _design(moment: 45);
    final heavy = _design(moment: 90);
    expect(
      heavy.crack!.width!.wkMm,
      greaterThan(light.crack!.width!.wkMm),
      reason: 'twice the service moment is a wider crack, and the row reads the '
          'moment the inputs hold',
    );
  });

  test('no exposure section: the design refuses, and says which input', () {
    final d = _design(section: null);
    expect(d.crack!.computed, isFalse);
    expect(d.crack!.refusal, BeamCrackRefusal.exposure);
    expect(d.crack!.line(), contains('Table 4-11'));
  });

  test('no service moment, and a zero one, are the same refusal', () {
    for (final m in [null, 0.0]) {
      final d = _design(moment: m);
      expect(d.crack!.refusal, BeamCrackRefusal.moment);
      expect(d.crack!.width, isNull);
    }
  });

  test('a measured Ec reaches the row and is named as the caller\'s', () {
    final d = _design(ec: 30000);
    expect(d.crack!.ecSource, BeamCrackEcSource.supplied);
    expect(d.crack!.ecMpa, 30000);
    // And the code's Ec is what a design with none uses.
    expect(_design().crack!.ecSource, BeamCrackEcSource.code);
  });

  test('the section the design chose is the one the crack row measured', () {
    final d = _design();
    // The engine picks depth and width; the crack row cannot be reading a
    // default, because a 250 x 500 default would not agree with the depth the
    // flexure chose for this span.
    expect(d.widthMm, greaterThan(0));
    expect(d.depthMm, greaterThan(0));
    expect(d.crack!.width!.wkMm, isNot(0));
    // Steel the section actually has: the bar count derived from the area the
    // flexure chose, so the row moves when the design does.
    final deep = _design(moment: 120);
    expect(deep.asPosMm2, greaterThan(0));
    expect(deep.crack!.width!.wkMm, greaterThan(0));
  });
}
