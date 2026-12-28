// The two curves of beam_interaction.dart, sampled by the engine itself, as CSV.
//
// This exists because the curve has to be seen before it is trusted, and the
// machine the code is written on has no toolchain to run it. It imports the
// engine and calls its own functions - no formula is repeated here - so the
// points in the CSV are the points the app draws.
//
//   dart run tool/beam_interaction_points.dart > /tmp/curves.csv
//   python3 tool/plot_beam_interaction.py /tmp/curves.csv /tmp/curves.png
//
// The section is the lecture's own worked example: 250 x 600, d = 560, fcu 30,
// fy 400, two-leg 8 mm links. It is a proof section, not a project's.
import 'dart:io';
import 'dart:math' as math;

import '../lib/engine/design/beam/beam_interaction.dart';

void main() {
  const double widthMm = 250;
  const double depthMm = 560;
  const double grossDepthMm = 600;
  const double fcu = 30;
  const double fy = 400;
  const double asMinMm2 = 400;

  final BeamFlexureCurve flexure = BeamFlexureCurve(
    widthMm: widthMm,
    depthMm: depthMm,
    grossDepthMm: grossDepthMm,
    fcu: fcu,
    fy: fy,
    asMinMm2: asMinMm2,
    flangeWidthMm: widthMm,
  );
  // The two stresses are the engine's own: q_cu = 0.16 sqrt(fcu/gammaC) and
  // q_umax = 0.70 sqrt(fcu/gammaC), the values BeamShearCurve.of reads off a
  // design. They are passed here because a proof section has no design behind
  // it; they are not a second statement of the clause.
  final BeamShearCurve shear = BeamShearCurve(
    widthMm: widthMm,
    depthMm: depthMm,
    fcu: fcu,
    fys: 240,
    stirrupLegs: 2,
    stirrupBarMm: 8,
    qcuMPa: 0.16 * math.sqrt(fcu / 1.5),
    qUmaxMPa: 0.70 * math.sqrt(fcu / 1.5),
  );

  // The flexure curve from the minimum steel to the steel the section is full
  // at: past that the curve turns over and the extra bars add nothing.
  stdout.writeln('curve,x,y');
  final double full = flexure.fullSteelMm2;
  for (var i = 0; i <= 60; i++) {
    final double as = asMinMm2 + (full - asMinMm2) * i / 60;
    stdout.writeln('flexure,${as.toStringAsFixed(3)},'
        '${flexure.momentKNm(as).toStringAsFixed(6)}');
  }
  // The two lines the chart marks on the flexure curve.
  stdout.writeln('minsteel,${asMinMm2.toStringAsFixed(3)},'
      '${flexure.momentAtMinSteelKNm.toStringAsFixed(6)}');
  stdout.writeln('full,${full.toStringAsFixed(3)},'
      '${flexure.maxMomentKNm.toStringAsFixed(6)}');

  // The shear curve over the spacings a beam is actually detailed at.
  for (var s = 75; s <= 300; s += 5) {
    stdout.writeln('shear,${s.toStringAsFixed(3)},'
        '${shear.capacityKN(s.toDouble()).toStringAsFixed(6)}');
  }
  stdout.writeln('concrete,75,${shear.concreteKN.toStringAsFixed(6)}');
  stdout.writeln('ceiling,75,${shear.ceilingKN.toStringAsFixed(6)}');
}
