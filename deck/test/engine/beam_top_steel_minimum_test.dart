// cl. 4-2-1-2-4-ج on the hogging face: the minimum longitudinal steel is a
// minimum on the steel in tension, and the top bars are tension steel.
//
// The engine floored the sagging face and not the hogging one: a 300 x 500
// carrying 40 kN.m came back with 269 mm2 on top where the clause's floor is
// 375. The independent twin found it (six sections, 54 quantities, three above
// 0.1 per cent), not this file: a test that compares the engine with itself
// cannot see a rule that was never called.
//
// What is checked here is the rule, on every face of every section: the steel
// the engine reports is not below the floor computed from the same clause, on
// that face's own effective depth and against that face's own flexural steel.
// The floor is computed here from beamAsMinMm2 and flexureAs - the clause's own
// functions, called the way the clause states them - so a change that lowered
// the floor on both sides at once would still fail.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart' show flexureAs;

const double _fcu = 30, _fy = 400;

/// The clause's floor on one face, mm2, computed from that face's depth and
/// that face's flexural steel.
double _floorOn({
  required double b,
  required double h,
  required double d,
  required double muKnM,
}) {
  final double asFlex =
      flexureAs(muKnM, d, 0.67 * _fcu / 1.5, _fy / 1.15, b: b);
  return beamAsMinMm2(
    widthMm: b,
    effectiveDepthMm: d,
    depthMm: h,
    fcu: _fcu,
    fy: _fy,
    asFlexMm2: asFlex,
    mildSteel: false,
  ).mm2;
}

BeamResult _design(double b, double h, double muPos, double muNeg, double q) =>
    designBeam(
      width: b,
      depth: h,
      fcu: _fcu,
      fy: _fy,
      fys: _fy,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: muPos,
      muNegLeft: muNeg,
      muNegRight: muNeg,
      qSupport: q,
      stirrupLegs: 2,
      stirrupBar: 8,
      mildSteel: false,
    );

void main() {
  test('every face of every section is at or above the clause floor', () {
    const List<List<double>> sections = <List<double>>[
      <double>[250, 500, 80, 60, 90],
      <double>[250, 600, 120, 90, 120],
      <double>[300, 700, 200, 150, 160],
      <double>[300, 500, 60, 40, 70],
      <double>[400, 800, 300, 220, 220],
      <double>[250, 450, 40, 30, 50],
    ];
    for (final List<double> s in sections) {
      final double b = s[0], h = s[1], muPos = s[2], muNeg = s[3], q = s[4];
      final BeamResult r = _design(b, h, muPos, muNeg, q);
      final String where = '${b.toStringAsFixed(0)}x${h.toStringAsFixed(0)} '
          'M+ ${muPos.toStringAsFixed(0)} M- ${muNeg.toStringAsFixed(0)}';
      final double floorBottom =
          _floorOn(b: b, h: h, d: r.dBottom, muKnM: muPos);
      final double floorTopLeft =
          _floorOn(b: b, h: h, d: r.dTop, muKnM: muNeg);
      final double floorTopRight =
          _floorOn(b: b, h: h, d: r.dTop, muKnM: muNeg);
      expect(r.asPos, greaterThanOrEqualTo(floorBottom - 1e-9),
          reason: '$where: the bottom steel ${r.asPos} is below its floor '
              '$floorBottom');
      expect(r.asNegLeft, greaterThanOrEqualTo(floorTopLeft - 1e-9),
          reason: '$where: the top steel at the left face ${r.asNegLeft} is '
              'below its floor $floorTopLeft');
      expect(r.asNegRight, greaterThanOrEqualTo(floorTopRight - 1e-9),
          reason: '$where: the top steel at the right face ${r.asNegRight} is '
              'below its floor $floorTopRight');
    }
  });

  test('300x500 with M- 40: the floor governs the top steel, and the row says '
      'the number', () {
    final BeamResult r = _design(300, 500, 60, 40, 70);
    // The moment alone needs 269 mm2 on the top face; the clause's floor on
    // that face is 350.24 for deformed steel at f_cu 30. The engine reports the
    // floor, and that is the number the schedule carries.
    expect(r.asNegLeft, closeTo(350.2447, 0.01),
        reason: 'the top steel is the clause floor, not the moment\'s 269.42');
    expect(r.asNegLeft, greaterThan(269.42),
        reason: 'the moment alone would give less, which is what the engine '
            'used to report');
  });
}
