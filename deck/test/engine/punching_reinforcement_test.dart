// The punching reinforcement, Eqs [4-47] of 4-2-2-3-1 (هـ), printed p.4-28.
//
// Every expected number below is the print's arithmetic, worked by hand and
// written here with the step that produced it. There is no cell of his to match
// on this one: the workbook's `Punching-RFT` tab divides q_up - q_cu by fy with
// its own 1.15, which is Eq [4-47-ب] with the concrete's whole q_cu in place of
// the cracked share 0.12 lambda_s sqrt(f_cu/gamma_c), and its lambda_s is
// fixed at one. So the tab is a comparison, not a reference.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/punching/punching_engine.dart';
import 'package:astruct/engine/design/punching/punching_reinforcement.dart';

PunchReinforcementInput input({
  int columnType = 1,
  double a = 300,
  double b = 300,
  double d = 220,
  double qup = 800,
  double fcu = 25,
  double fy = 240,
  double slab = 250,
  double spacing = 100,
  int legs = 4,
  double phi = 10,
  double longSpan = 6000,
  double shortSpan = 5000,
}) => PunchReinforcementInput(
  punch: PunchInput(
    columnType: columnType,
    aMm: a,
    bMm: b,
    dMm: d,
    qupKn: qup,
  ),
  config: PunchConfig(fcu: fcu),
  slabThicknessMm: slab,
  fyMpa: fy,
  gammaS: 1.15,
  barDiameterMm: phi,
  legsPerRow: legs,
  spacingMm: spacing,
  longSpanMm: longSpan,
  shortSpanMm: shortSpan,
);

void main() {
  group('the three column types carry the code\'s own alpha', () {
    // alpha is 4 interior, 3 edge, 2 corner (p.4-28), and it enters q_cup
    // through Eq [4-46-أ]. The perimeter differs too, so the two are asserted
    // separately: a test that only checks the verdict cannot tell a wrong
    // alpha from a wrong bo.
    test('interior: bo 2080, alpha 4, q_up 1.748', () {
      final r = input().design()!;
      expect(r.check.alpha, 4);
      expect(r.check.boMm, 2080);
      expect(r.check.lambdaS, 1.0);
      expect(r.check.qupConcentric, closeTo(1.74825, 1e-5));
      // 0.12 * 1 * sqrt(25/1.5) = 0.48990
      expect(r.qCrackedConcrete, closeTo(0.48990, 1e-5));
      // 1.74825 - 0.48990 = 1.25835
      expect(r.qSupRequired, closeTo(1.25835, 1e-5));
      // 1.25835 * 100 * 2080 * 1.15 / 240 = 1254.16 mm2 over one row
      expect(r.asRequiredMm2, closeTo(1254.16, 0.01));
      // / 78.54 per phi10 = 15.97, so 16 legs
      expect(r.legsRequired, 16);
    });

    test('edge: bo 1500, alpha 3, and a 400 steel used at 350', () {
      final r = input(
        columnType: 2,
        b: 500,
        d: 200,
        qup: 400,
        fcu: 30,
        fy: 400,
      ).design()!;
      expect(r.check.alpha, 3);
      expect(r.check.boMm, 1500);
      // p.4-28: the stirrup yield is taken as no more than 350 N/mm2.
      expect(r.fyUsedMpa, 350);
      expect(r.fyCapped, isTrue);
      expect(r.qCrackedConcrete, closeTo(0.53666, 1e-5));
      expect(r.asRequiredMm2, closeTo(392.65, 0.01));
      expect(r.legsRequired, 5);
    });

    test('corner: bo 950, alpha 2', () {
      final r = input(
        columnType: 3,
        b: 400,
        d: 250,
        qup: 300,
      ).design()!;
      expect(r.check.alpha, 2);
      expect(r.check.boMm, 950);
      expect(r.asRequiredMm2, closeTo(351.99, 0.01));
      expect(r.legsRequired, 5);
    });
  });

  group('the two extension rules, and the stricter one wins', () {
    test('sixth of the larger span governs over 2d on a long span', () {
      final r = input().design()!;
      // 2 * 220 = 440 from the face, 6000 / 6 = 1000 from the axes.
      expect(r.extensionFromFaceMm, 440);
      expect(r.extensionFromAxesMm, closeTo(1000, 1e-9));
      expect(r.extensionMm, closeTo(1000, 1e-9));
      // A quarter of the smaller span is 1250, so 1000 is inside it.
      expect(r.extensionLimitMm, closeTo(1250, 1e-9));
      expect(r.refusals, isEmpty);
      // 1000 / 100 = 10 rows, never fewer than two.
      expect(r.rowsRequired, 10);
    });

    test('2d governs on a short span, and collides with the quarter', () {
      final r = input(
        d: 600,
        qup: 2000,
        slab: 600,
        longSpan: 2400,
        shortSpan: 1000,
      ).design()!;
      expect(r.extensionFromFaceMm, 1200);
      expect(r.extensionFromAxesMm, closeTo(400, 1e-9));
      expect(r.extensionMm, 1200);
      expect(r.extensionLimitMm, closeTo(250, 1e-9));
      // The two rules cannot both be met: refused by name, not silently chosen.
      expect(r.state, PunchState.fail);
      expect(r.refusals, contains(punchRftExtensionConflict));
    });
  });

  group('lambda_s is a function of depth, and the print says so', () {
    test('one at 220 mm, where every slab and footing sits', () {
      final r = input().design()!;
      expect(r.check.lambdaS, 1.0);
    });

    test('0.821 at 2200 mm, and no stirrups are needed there', () {
      final r = input(
        a: 1000,
        b: 1000,
        d: 2200,
        qup: 9000,
        slab: 2400,
      ).design()!;
      // (1000/2200)^0.25 = 0.8211
      expect(r.check.lambdaS, closeTo(0.8211, 1e-4));
      // q_up 0.320 is inside 0.12 * 0.8211 * sqrt(25/1.5) = 0.402, so no steel.
      expect(r.needsReinforcement, isFalse);
      expect(r.verdict, punchRftNotRequired);
    });

    test('a capacity computed with lambda_s = 1 would be above the limit', () {
      // The workbook's AD and AE cells fix lambda_s at one. Eq [4-46-ج] is
      // 0.316 lambda_s sqrt(f_cu/gamma_c), so at d = 2200 the print's term is
      // 0.316 * 0.8211 * sqrt(25/1.5) = 1.0593 against the tab's 1.2901.
      final root = math.sqrt(25 / 1.5);
      const lambdaS = 0.8211;
      final withLambda = 0.316 * lambdaS * root;
      final withOne = 0.316 * 1.0 * root;
      expect(withLambda, closeTo(1.0593, 1e-4));
      expect(withOne, closeTo(1.2901, 1e-4));
      expect((withOne / withLambda - 1) * 100, closeTo(21.8, 0.2));
    });
  });

  group('refusals carry their clause', () {
    test('a slab under 250 mm is refused by p.4-26 item (د)', () {
      final r = input(slab: 200).design()!;
      expect(r.state, PunchState.fail);
      expect(r.refusals, contains(punchRftSlabThin));
    });

    test('a spacing over d/2 is refused by Fig 4-14', () {
      final r = input(spacing: 150).design()!;
      expect(r.spacingLimitMm, 110);
      expect(r.refusals, contains(punchRftSpacing));
    });

    test('a force over q_upmax is refused by Eq [4-47-ج]', () {
      final r = input(qup: 1500, d: 150).design()!;
      // q_upmax = 0.45 sqrt(25/1.5) = 1.837
      expect(r.qUpMax, closeTo(1.83712, 1e-5));
      expect(r.refusals, contains(punchRftOverMax));
    });
  });

  test('no grade, no design - the same refusal the check makes', () {
    final r = PunchReinforcementInput(
      punch: const PunchInput(
        columnType: 1,
        aMm: 300,
        bMm: 300,
        dMm: 220,
        qupKn: 800,
      ),
      config: const PunchConfig(),
      slabThicknessMm: 250,
      fyMpa: 240,
      gammaS: 1.15,
      barDiameterMm: 10,
      legsPerRow: 4,
      spacingMm: 100,
      longSpanMm: 6000,
      shortSpanMm: 5000,
    ).design();
    expect(r, isNull);
  });
}
