// Which face is in tension is an input, not a convention.
//
// y_t in Eq [4-71] is the distance from the centroid to the face in tension,
// and on a rectangle it is h/2 whichever face that is - so the question never
// came up. A T section's centroid sits near its flange: on the reference beam
// below the distance is 191.9 mm to the top and 408.1 mm to the bottom. A
// cantilever is in tension at the top and a span in sagging at the bottom, so a
// calculation that keeps one convention is wrong for the other, quietly, with a
// number that looks like a number.
//
// Two things are tested: the face is asked for, and a flanged section cannot
// arrive with an inertia and no distance - because that is the state in which
// the code used to fall back to h/2 and print a plausible M_cr for a section
// whose centroid is nowhere near mid-depth.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_deflection.dart';
import 'package:astruct/engine/design/beam/section_properties.dart';

const double _webB = 250, _overallH = 600, _flangeB = 1200, _flangeT = 140;

SectionProperties _t() => tSectionProperties(const TSection(
      flangeWidthMm: _flangeB,
      flangeThicknessMm: _flangeT,
      overallDepthMm: _overallH,
      webWidthMm: _webB,
    ));

BeamDeflectionInputs _inputs({
  double? igMm4,
  double? ytMm,
  TensionFace face = TensionFace.bottom,
}) =>
    BeamDeflectionInputs(
      widthMm: _webB,
      depthMm: _overallH,
      effectiveDepthMm: 550,
      spanMm: 6000,
      asMm2: 804,
      asDashMm2: 0,
      fcu: 30,
      fy: 400,
      eNmm2: 26000,
      modularRatio: 200000 / 26000,
      wDeadKnm: 20,
      wLiveKnm: 10,
      sustainedLiveFraction: 0.3,
      zeta1: 2.0,
      zeta2: 1.4,
      adjoiningAffected: true,
      supportFactor: 5 / 384,
      igMm4: igMm4,
      ytMm: ytMm,
      tensionFace: face,
    );

void main() {
  test('a flanged inertia without a distance to the tension face is refused', () {
    expect(
      () => beamDeflection(_inputs(igMm4: _t().inertiaAboutXMm4)),
      throwsArgumentError,
      reason: 'I_g without y_t is the state that used to print h/2 for a '
          'section whose centroid is not at mid-depth',
    );
  });

  test('the two faces of a T are not the same distance', () {
    final SectionProperties p = _t();
    final double top = p.tensionFibreMm(_overallH, TensionFace.top);
    final double bottom = p.tensionFibreMm(_overallH, TensionFace.bottom);
    expect(top, closeTo(191.9, 0.1));
    expect(bottom, closeTo(408.1, 0.1));
    expect(bottom / top, greaterThan(2.0),
        reason: 'the two answers differ by more than the depth of the flange');
  });

  test('a cantilever reads M_cr against the top face and a span against the bottom', () {
    final SectionProperties p = _t();
    final BeamDeflection cantilever = beamDeflection(_inputs(
      igMm4: p.inertiaAboutXMm4,
      ytMm: p.tensionFibreMm(_overallH, TensionFace.top),
      face: TensionFace.top,
    ));
    final BeamDeflection span = beamDeflection(_inputs(
      igMm4: p.inertiaAboutXMm4,
      ytMm: p.tensionFibreMm(_overallH, TensionFace.bottom),
    ));
    // M_cr is I_g / y_t: the nearer face cracks the section at a higher moment.
    expect(cantilever.mCrKNm, greaterThan(span.mCrKNm));
    expect(
      cantilever.mCrKNm / span.mCrKNm,
      closeTo(408.1 / 191.9, 0.01),
      reason: 'the ratio of the two M_cr is the ratio of the two y_t, which is '
          'the whole reason the face has to be stated',
    );
  });

  test('a rectangle is the same number from both faces', () {
    final BeamDeflection bottom = beamDeflection(_inputs());
    final BeamDeflection top =
        beamDeflection(_inputs(face: TensionFace.top));
    expect(top.mCrKNm, closeTo(bottom.mCrKNm, 1e-9));
  });
}
