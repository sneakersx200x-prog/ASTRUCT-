// The cl. 3-4-1 calculation, and the field it refuses without.
//
// The row is not allowed to invent the sustained share of the live load: the
// code does not give it, and a default here would be a deflection on a load
// nobody stated. These tests hold both halves: no share means NOT CALCULATED
// naming the field, and a share means a number with every term printed.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_deflection.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';

import 'stair_project_test_support.dart';

void main() {
  const base = StairInput(landingSupport: LandingSupport.beam, fcu: 25, fy: 400, coverMm: 20);

  test('no sustained share: the calculation is refused by name', () {
    final r = stairDeflectionCalculation(
      deadKnm2: 4.0,
      liveKnm2: 3.0,
      sustainedShare: null,
      spanMm: 3150,
      thicknessMm: 90,
      effectiveDepthMm: 66,
      asMm2PerM: 800,
      cosTheta: 1,
      fcu: 25,
      fy: 400,
      restraint: StairRestraint.simplySupported,
    );
    expect(r, isNull);
  });

  test('a share of 100% gives exactly alpha times the immediate deflection', () {
    // With every bit of the live load sustained, the sustained part is the whole
    // load, so total = immediate + (alpha - 1) x immediate = alpha x immediate.
    final r = stairDeflectionCalculation(
      deadKnm2: 4.0,
      liveKnm2: 3.0,
      sustainedShare: 1.0,
      spanMm: 3150,
      thicknessMm: 150,
      effectiveDepthMm: 126,
      asMm2PerM: 800,
      cosTheta: 1,
      fcu: 25,
      fy: 400,
      restraint: StairRestraint.simplySupported,
    )!;
    expect(r.alpha, 2.0);
    expect(r.deltaSustainedImmediateMm, closeTo(r.deltaTotalImmediateMm, 1e-9));
    expect(r.deltaTotalMm, closeTo(2 * r.deltaTotalImmediateMm, 1e-9));
    expect(r.limit.divisor, 250);
  });

  test('a smaller share gives a smaller total, and alpha stays 2.00', () {
    StairDeflectionCalculation at(double share) => stairDeflectionCalculation(
      deadKnm2: 4.0,
      liveKnm2: 3.0,
      sustainedShare: share,
      spanMm: 3150,
      thicknessMm: 150,
      effectiveDepthMm: 126,
      asMm2PerM: 800,
      cosTheta: 1,
      fcu: 25,
      fy: 400,
      restraint: StairRestraint.simplySupported,
    )!;
    final zero = at(0);
    final thirty = at(0.3);
    final full = at(1);
    // Even at a zero share the dead load creeps: the sustained part is the dead
    // load, so the total is above the immediate total and never equal to it.
    expect(zero.deltaTotalMm, greaterThan(zero.deltaTotalImmediateMm));
    expect(thirty.deltaTotalMm, greaterThan(zero.deltaTotalMm));
    expect(full.deltaTotalMm, greaterThan(thirty.deltaTotalMm));
    expect(thirty.line, contains('alpha = 2.00'));
    expect(thirty.line, contains('30% is sustained'));
  });

  test('a share outside 0 to 1 is refused, not clamped', () {
    for (final bad in [-0.1, 1.5]) {
      expect(
        stairDeflectionCalculation(
          deadKnm2: 4,
          liveKnm2: 3,
          sustainedShare: bad,
          spanMm: 3150,
          thicknessMm: 150,
          effectiveDepthMm: 126,
          asMm2PerM: 800,
          cosTheta: 1,
          fcu: 25,
          fy: 400,
          restraint: StairRestraint.simplySupported,
        ),
        isNull,
      );
    }
  });

  test('the sheet refuses without the field and calculates with it', () {
    final space = StairSpaceSolver.solve(
      const StairSpaceInput(),
      project: stairProjectAtStoreyHeightMm(3000),
    );
    // 90 mm waist: the table does not exempt this member, so the calculation
    // is required and the missing field is the sustained share.
    final without = StairDetailer.detail(
      spaceInput: const StairSpaceInput(),
      base: base.copyWith(
        thicknessMm: 90,
        thicknessMode: StairThicknessMode.manual,
      ),
      space: space,
    );
    final rowA = without.checks.firstWhere((c) => c.name == 'Deflection');
    expect(rowA.passes, isFalse);
    expect(rowA.detail, contains('NOT CALCULATED'));
    expect(rowA.detail, contains('Sustained share'));

    final withShare = StairDetailer.detail(
      spaceInput: const StairSpaceInput(),
      base: base.copyWith(
        thicknessMm: 90,
        thicknessMode: StairThicknessMode.manual,
        liveSustainedShare: 0.3,
      ),
      space: space,
    );
    final rowB = withShare.checks.firstWhere((c) => c.name == 'Deflection');
    expect(rowB.detail, anyOf(contains('PASS'), contains('FAIL')));
    expect(rowB.detail, contains('delta '));
    expect(rowB.detail, contains('L/250'));
    expect(rowB.detail, isNot(contains('NOT CALCULATED')));
  });

  test('the live-load part is the difference Eq [4-77] defines', () {
    final r = stairDeflectionCalculation(
      deadKnm2: 4,
      liveKnm2: 3,
      sustainedShare: 0.3,
      spanMm: 3150,
      thicknessMm: 150,
      effectiveDepthMm: 126,
      asMm2PerM: 800,
      cosTheta: 1,
      fcu: 25,
      fy: 400,
      restraint: StairRestraint.simplySupported,
    )!;
    // delta_s = delta_D+L - delta_D, measured, not a second analysis.
    expect(
      r.deltaLiveMm,
      closeTo(r.deltaTotalImmediateMm - r.deltaDeadImmediateMm, 1e-12),
    );
    expect(r.deltaDeadImmediateMm, greaterThan(0));
    expect(r.deltaLiveMm, greaterThan(0));
    expect(r.liveLimit.divisor, 360);
  });

  test('a flight that passes L/250 and fails L/360 is not a pass', () {
    // Measured: span 5000, dead 0.2, live 3.0, t 120. The total is 15.87 against
    // 20.00 and holds; the live part is 14.01 against 13.89 and does not. The
    // old verdict read the first number only and called this green.
    final r = stairDeflectionCalculation(
      deadKnm2: 0.2,
      liveKnm2: 3,
      sustainedShare: 0,
      spanMm: 5000,
      thicknessMm: 120,
      effectiveDepthMm: 96,
      asMm2PerM: 800,
      cosTheta: 1,
      fcu: 25,
      fy: 400,
      restraint: StairRestraint.simplySupported,
    )!;
    expect(r.deltaTotalMm, lessThanOrEqualTo(r.allowedMm));
    expect(r.liveOk, isFalse);
    expect(r.ok, isFalse);
  });

  test('mu-prime is read from the steel when it is given', () {
    StairDeflectionCalculation at({double? asPrime}) =>
        stairDeflectionCalculation(
          deadKnm2: 4,
          liveKnm2: 3,
          sustainedShare: 0.3,
          spanMm: 3150,
          thicknessMm: 150,
          effectiveDepthMm: 126,
          asMm2PerM: 800,
          cosTheta: 1,
          fcu: 25,
          fy: 400,
          restraint: StairRestraint.simplySupported,
          asPrimeMm2PerM: asPrime,
        )!;
    final assumed = at();
    final read = at(asPrime: 226);
    expect(assumed.muDashStated, isFalse);
    expect(assumed.muDash, 0);
    expect(assumed.alpha, closeTo(2.00, 1e-12));
    expect(assumed.line, contains('as a stated assumption'));
    expect(read.muDashStated, isTrue);
    expect(read.muDash, closeTo(226 / (1000 * 126), 1e-12));
    // More compression steel means less creep, so a smaller alpha and a smaller
    // total: the assumption was not conservative in the direction it looked.
    expect(read.alpha, lessThan(assumed.alpha));
    expect(read.deltaTotalMm, lessThan(assumed.deltaTotalMm));
  });
}
