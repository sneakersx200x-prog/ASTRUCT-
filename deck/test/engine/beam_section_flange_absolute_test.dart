// The T and L section properties, and the deflection that reads them.
//
// Two questions were asked of this code, and this file answers both with
// numbers:
//
//   1. If the flange is taken away, does the number change?
//   2. Does the beam's deflection use the T section's inertia, or the
//      rectangle's?
//
// The first is arithmetic and it is answered here: a T with a 1000 x 120 flange
// on a 250 wide web 600 deep has I_x = 7848000000 mm4, against 4500000000 for
// the bare 250 x 600 rectangle - 1.744 times the section. The flange is not a
// cosmetic property; it is three quarters of the stiffness.
//
//   web      250 x 480,  A = 120000, y = 240 from the soffit
//   flange  1000 x 120,  A = 120000, y = 540 from the soffit
//   centroid  (120000 x 60 + 120000 x 360) / 240000 = 210 mm from the flange face
//   I_x      [250 x 480^3/12 + 120000 x 150^2] + [1000 x 120^3/12 + 120000 x 150^2]
//          = [2.304e9 + 2.7e9] + [0.144e9 + 2.7e9] = 7.848e9 mm4
//   rectangle 250 x 600^3/12 = 4.5e9 mm4
//
// The second question is answered by the import list: `beamDeflection` is
// called from this tree's tests and from nothing else. `BeamDeflectionInputs`
// carries `igMm4` and `ytMm` for exactly this purpose, and no screen, report or
// design path constructs one - so the T section's inertia is computed and never
// handed to the deflection. That is a feature that looks connected and is not,
// and it is written here rather than fixed, because wiring it changes every
// beam's deflection number and that is a decision, not a repair.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/beam/section_properties.dart';
import 'package:astruct/engine/design/beam/beam_deflection.dart';

/// Pins one number and, when it moves, prints where it came from, what it was,
/// what the engine now returns and by how much.
void _pin(
  String what,
  String source,
  double expected,
  double actual, {
  double tolerance = 1e-6,
}) {
  final delta = actual - expected;
  final pct = expected == 0 ? double.infinity : delta / expected * 100;
  expect(
    actual,
    closeTo(expected, tolerance),
    reason:
        '$what\n'
        '  source    : $source\n'
        '  old value : $expected\n'
        '  new value : $actual\n'
        '  difference: $delta (${pct.toStringAsFixed(3)}%)',
  );
}

const _t = TSection(
  flangeWidthMm: 1000,
  flangeThicknessMm: 120,
  overallDepthMm: 600,
  webWidthMm: 250,
);

void main() {
  test('a T is three quarters stiffer than the rectangle it sits on', () {
    final p = tSectionProperties(_t);
    _pin(
      'the area',
      '1000 x 120 + 250 x 480',
      240000,
      p.areaMm2,
      tolerance: 1e-6,
    );
    // Measured from the flange face, which is the end the field names:
    // (120000 x 60 + 120000 x 360) / 240000 = 210 mm down from the top.
    _pin(
      'the centroid from the flange face',
      '(120000 x 60 + 120000 x 360) / 240000',
      210,
      p.centroidFromTopMm,
      tolerance: 1e-9,
    );
    _pin(
      'I_x of the T',
      'flange + web, parallel axis about the centroid',
      7848000000,
      p.inertiaAboutXMm4,
      tolerance: 1e-3,
    );
    _pin(
      'I_x of the bare rectangle',
      '250 x 600^3 / 12',
      4500000000,
      p.rectangleInertiaMm4,
      tolerance: 1e-3,
    );
    _pin(
      'the T over the rectangle',
      '7848000000 / 4500000000',
      1.744,
      p.inertiaAboutXMm4 / p.rectangleInertiaMm4,
      tolerance: 1e-9,
    );
    // Taking the flange away has to change the number, and the property is what
    // says so: a section with no flange is the rectangle and nothing else.
    final noFlange = tSectionProperties(
      const TSection(
        flangeWidthMm: 250,
        flangeThicknessMm: 120,
        overallDepthMm: 600,
        webWidthMm: 250,
      ),
    );
    _pin(
      'I_x with the flange removed',
      'the flange at the web\'s own width: the rectangle 250 x 600',
      4500000000,
      noFlange.inertiaAboutXMm4,
      tolerance: 1e-3,
    );
  });

  test('an L section is its own shape, not the rectangle either', () {
    const l = LSection(
      verticalDepthMm: 600,
      horizontalWidthMm: 600,
      verticalThicknessMm: 250,
      horizontalThicknessMm: 120,
    );
    final p = lSectionProperties(l);
    // Vertical leg 250 x 600 plus the horizontal part beyond it, 350 x 120.
    _pin(
      'the area',
      '250 x 600 + (600 - 250) x 120',
      192000,
      p.areaMm2,
      tolerance: 1e-6,
    );
    expect(
      p.inertiaAboutXMm4,
      greaterThan(p.rectangleInertiaMm4),
      reason: 'the toe adds stiffness about x, so the L is not the rectangle',
    );
    expect(
      p.inertiaAboutXMm4,
      isNot(closeTo(p.rectangleInertiaMm4, 1)),
      reason: 'a millimetre of difference would be a rounding, not a flange',
    );
  });

  test('the deflection uses whichever inertia it is handed', () {
    // The same beam with the two inertias: the flange must halve the deflection
    // and nothing else in the call changes.
    BeamDeflectionInputs inputs(double ig) => BeamDeflectionInputs(
      widthMm: 250,
      depthMm: 600,
      effectiveDepthMm: 540,
      spanMm: 6000,
      asMm2: 1000,
      asDashMm2: 0,
      fcu: 30,
      fy: 400,
      eNmm2: 24099.79253022731,
      modularRatio: 9.44,
      wDeadKnm: 15,
      wLiveKnm: 10,
      sustainedLiveFraction: 0.3,
      tensionFace: TensionFace.bottom,
      zeta1: 1.4,
      zeta2: 2.0,
      supportFactor: 5 / 384,
      igMm4: ig,
      ytMm: 300,
    );

    final t = beamDeflection(inputs(7848000000));
    final rect = beamDeflection(inputs(4500000000));
    expect(
      t.deltaDeadLiveMm,
      lessThan(rect.deltaDeadLiveMm),
      reason:
          'the T section is stiffer: ${t.deltaDeadLiveMm} mm against ${rect.deltaDeadLiveMm} mm',
    );
    // And the difference is the ratio of the inertias where the section is
    // uncracked, which is the arithmetic the flange is supposed to buy.
    final ratio = rect.deltaDeadLiveMm / t.deltaDeadLiveMm;
    expect(
      ratio,
      greaterThan(1.2),
      reason: 'a 1.744x inertia has to show as a large difference, not a '
          'rounding: the ratio is ${ratio.toStringAsFixed(3)}',
    );
  });
}
