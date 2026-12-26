import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/beam_engine.dart';
import 'package:astruct/k_limits.dart';
import 'package:astruct/slab_engine.dart' show flexureAs;

// Doubly reinforced rectangular section, ECP 203-2025 cl. 4-2-1-2-د:
// Eq [4-6] and [4-7] printed p.4-8, the five conditions printed p.4-9.
//
// The governing limit is the app's own AZ8 limit (kKlim), the same one the
// section search uses: one limit, one rule. The block depth at that limit is
// a_max = 0.8 (c/d)_lim d, which is d (1 - sqrt(1 - 2 kKlim)), and NOT kKlim d.
// Every reference number below is worked out by hand from that rule and quoted
// so that a change in the arithmetic is caught:
//   Mu,max = kKlim (0.67 fcu/gc) b d^2
//   a,max  = 0.8 (c/d)lim d = d - sqrt(d^2 - 2 Mu,max/((0.67 fcu/gc) b))
//   As'    = (Mu - Mu,max) / ((fy/gs)(d - d'))
//   As     = ((0.67 fcu/gc) b a,max + As' fy/gs) / (fy/gs)
//   fs'    = 0.003 (x,max - d')/x,max * 200000,  x,max = a,max / 0.8
//
// The limit, and what the number is: c/d = 0.31 at f_y 420 is printed in the
// table on p.4-7 and it is a DEPTH RATIO, not the resistance coefficient. The
// coefficient that goes into Eq [4-4] (p.4-4) is Rmax = 0.146, and on the f_cd
// basis it is kKlim = 0.8(0.31)(1 - 0.4(0.31)) = 0.217248. Three routes agree:
// from c/d, from the printed Rmax (0.146/0.67 = 0.2179), and from the table's
// own mu_max column (0.2170); the 0.3 % spread is the print's rounding.
//
// So Mu,lim on 250 x 600 with d 544 is 0.217248 * 13.4 * 250 * 544^2 / 1e6 =
// 215.38 kN.m, NOT 269.22: a draft of the module spec put the c/d ratio where
// the coefficient belongs and its limit came out 25 % high. Any test that
// compares against 269.22 is comparing against that mistake.

void main() {
  test('Table 4-1 and 4-2 rows are the printed values', () {
    expect(kTable41.length, 7);
    expect(kTable41[0].fy, 240);
    expect(kTable41[3].cmaxOverD, 0.41);
    expect(kTable41[3].rmax, 0.186);
    expect(kTable42[3].cmaxOverD, 0.31);
    expect(kTable42[3].rmax, 0.146);
    // Between printed grades the row is interpolated: 360 sits 20% of the
    // way from 350 to 400. Table 4-1 without redistribution, Table 4-2 with
    // it, and the default is the app's own state, which is with it.
    final r41 = rMaxRowFor(360, redistribution: false);
    expect(r41.cmaxOverD, closeTo(0.444, 1e-9));
    expect(r41.rmax, closeTo(0.1946, 1e-9));
    final r = rMaxRowFor(360);
    expect(r.cmaxOverD, closeTo(0.344, 1e-9));
    expect(r.rmax, closeTo(0.1588, 1e-9));
    expect(rMaxRowFor(200).fy, 240);
    expect(rMaxRowFor(800).fy, 700);
    // The design limit and the printed table are one number: kKlim through
    // k_a = 0.8 is 0.67 Rmax to the print's rounding.
    for (final row in kTable42) {
      expect(row.rmax, closeTo(0.67 * kKlimFor(row.fy), 0.0015),
          reason: 'f_y ${row.fy}');
    }
  });

  test('the block depth at the limit is 0.8 c/d d, not kKlim d', () {
    // The old cap read kKlim as a depth: 0.217 d at f_y 420. a_max is 0.248 d.
    expect(blockDepthAtLimitMm(544, 420), closeTo(0.248 * 544, 1e-9));
    expect(
      blockDepthAtLimitMm(544, 420),
      closeTo(544 * (1 - math.sqrt(1 - 2 * kKlimFor(420))), 1e-9),
    );
  });

  test('the limit on the spec section is 215.38, not 269.22', () {
    // 250 x 600, cover 40, T16/T16/T8: d 544, d' 56. The singly limit at
    // f_y 420 is 0.217248 * 13.4 * 250 * 544^2 / 1e6.
    final r = designDoublyReinforced(
        width: 250, d: 544, dPrime: 56, fcu: 30, fy: 420, muKnm: 250);
    expect(r.muMax, closeTo(215.38, 0.05));
    expect(r.aMax, closeTo(134.9, 0.2));
    // 269.22 is the c/d ratio used as if it were the coefficient. It is not a
    // limit this engine has, and this line is here so nobody restores it.
    expect(r.muMax, isNot(closeTo(269.22, 1.0)));
  });

  test('A: 250x500, fcu 30, fy 420, d 500, d\' 50, Mu 450 kNm', () {
    final r = designDoublyReinforced(
        width: 250, d: 500, dPrime: 50, fcu: 30, fy: 420, muKnm: 450);
    expect(r.doublyReinforced, isTrue);
    expect(r.muMax, closeTo(181.95, 0.02));
    expect(r.aMax, closeTo(124.0, 0.1));
    expect(r.asPrime, closeTo(1631.0, 0.5));
    expect(r.as, closeTo(2768.4, 1.0));
    expect(r.fsPrime, closeTo(406.5, 1.0));
    expect(r.strainOk, isTrue);
    // d'/d = 0.10 exactly: the p.4-9 waiver needs < 0.10, so the check stays.
    expect(r.strainCheckRequired, isTrue);
    expect(r.asPrimeAbovePreferred, isTrue); // 58.9% > 4%, flagged only
    expect(r.leverArm, closeTo(438.0, 0.5));
    expect(r.ok, isTrue);
  });

  test('B: 300x550, fcu 35, fy 400, d\' 40, Mu 600 kNm', () {
    final r = designDoublyReinforced(
        width: 300, d: 550, dPrime: 40, fcu: 35, fy: 400, muKnm: 600);
    expect(r.muMax, closeTo(316.70, 0.02));
    expect(r.asPrime, closeTo(1597.0, 0.5));
    expect(r.as, closeTo(3495.5, 1.0));
    expect(r.strainCheckRequired, isFalse); // d'/d 0.0727 < 0.10
    expect(r.fsPrime, closeTo(463.6, 1.0));
    expect(r.ok, isTrue);
  });

  test('C: Mu under the limit stays singly reinforced on eq [4-2]', () {
    final r = designDoublyReinforced(
        width: 250, d: 500, dPrime: 50, fcu: 30, fy: 420, muKnm: 150);
    expect(r.doublyReinforced, isFalse);
    expect(r.asPrime, 0);
    expect(r.as, closeTo(912.13, 1.0));
  });

  test('D: fy 500 always carries the strain check, and here it fails', () {
    final r = designDoublyReinforced(
        width: 300, d: 600, dPrime: 60, fcu: 30, fy: 500, muKnm: 700);
    expect(r.muMax, closeTo(296.80, 0.02));
    expect(r.asPrime, closeTo(1717.3, 0.5));
    expect(r.as, closeTo(3004.4, 1.0));
    expect(r.strainCheckRequired, isTrue);
    // The block stops at a_max = 139.2 mm, so x is 174.0 mm and the
    // compression steel reaches 393 MPa against fyd 434.8.
    expect(r.fsPrime, closeTo(393.1, 1.0));
    expect(r.strainOk, isFalse);
    expect(r.ok, isFalse);
    expect(r.notes.any((n) => n.startsWith('FAIL | p.4-9 item 1')), isTrue);
  });

  test('p.4-9 item 5 is a floor on what is drawn, not a term in the '
      'strength equation', () {
    final r = designDoublyReinforced(
        width: 250, d: 500, dPrime: 50, fcu: 30, fy: 420, muKnm: 187.2);
    // Eq [4-6] asks for 32.0 mm2; the clause requires 10 per cent of As.
    expect(r.asPrime, closeTo(31.97, 0.1));
    expect(r.as, closeTo(1169.4, 1.0));
    expect(r.asPrimeOverAs, closeTo(0.0273, 1e-3));
    expect(r.asPrimeFloor, closeTo(116.9, 0.5));
    expect(r.asPrimeFloorMet, isFalse);
    expect(r.asPrimeBelowFloor, isTrue);
    expect(r.notes.any((n) => n.contains('item 5')), isTrue);
  });

  test('p.4-9 item 2: stirrup spacing over 15 db is a FAIL', () {
    final r = designDoublyReinforced(
        width: 250,
        d: 500,
        dPrime: 50,
        fcu: 30,
        fy: 420,
        muKnm: 450,
        compressionBarDiameter: 16,
        stirrupSpacing: 300);
    expect(r.notes.any((n) => n.startsWith('FAIL | p.4-9 item 2')), isTrue);
  });

  test('p.4-9 item 3 is named and not evaluated, because the code prints '
      'no limit for it', () {
    final r = designDoublyReinforced(
        width: 250, d: 500, dPrime: 50, fcu: 30, fy: 420, muKnm: 450);
    expect(r.notes.any((n) => n.contains('item 3')), isTrue);
    // Nothing numeric was invented for it.
    expect(r.notes.any((n) => n.contains('t/e')), isFalse);
    expect(r.notes.any((n) => n.contains('0.95')), isFalse);
  });

  test('the switch is on, and a capped-depth beam gets a section instead of '
      'infinity', () {
    expect(kDoublyReinforcedSection, isTrue);
    // 250 wide, 600 deep, fcu 30, fy 420, Mu 300: past the singly limit, so
    // before this unit the row carried the limit steel and a refusal. Not 700:
    // at 700 this section asks for 6268 mm2 across its two faces against the
    // 6000 mm2 it can hold, and it is refused for that instead.
    final r = designBeam(
      width: 250,
      depth: 600,
      fcu: 30,
      fy: 420,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 300,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 0,
    );
    expect(r.asPos.isFinite, isTrue);
    expect(r.asPos, closeTo(1655.3, 2.0));
    expect(r.asPrimePos, closeTo(383.7, 2.0));
    expect(r.steelFits, isTrue);
    // d'/d = 41/559 = 0.073 < 0.10, so the item 1 check is waived at fy 420.
    expect(r.doublyNote, contains('item 1 waived'));
    expect(r.flexureOk, isTrue);
  });

  test('a beam inside the limit is untouched by the switch', () {
    final r = designBeam(
      width: 250,
      depth: 600,
      fcu: 30,
      fy: 420,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 150,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 0,
    );
    expect(r.asPrimePos, 0);
    expect(r.doublyNote, isEmpty);
    // The singly reinforced answer, unchanged: a = 86.9 mm, As = 796.6 mm2.
    expect(r.asPos, closeTo(796.6, 1.0));
    // Item 5 still applies to it: the floor is a row of its own, and the
    // design provides no compression steel here.
    expect(r.asPrimeFloorPosMm2, closeTo(79.7, 0.5));
    expect(r.compressionSteelFloorNote, contains('NOT MET'));
  });

  test('item 5 holds on a doubly reinforced beam without changing its '
      'strength steel', () {
    final r = designBeam(
      width: 250,
      depth: 600,
      fcu: 30,
      fy: 420,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 300,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 0,
    );
    expect(r.asPrimeFloorPosMm2, closeTo(165.5, 0.5));
    expect(r.compressionSteelFloorNote, contains('holds'));
  });

  test('a section the steel does not fit in is refused, not caveated', () {
    // 250 x 300, fy 400, Mu 400 kN.m: eight times the singly limit, and the
    // two faces need 9866 mm2 against the 3000 mm2 a 250 x 300 can hold.
    // Before this ceiling the row returned that steel as a design.
    final r = designBeam(
      width: 250,
      depth: 300,
      fcu: 30,
      fy: 400,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 400,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 15,
    );
    expect(r.steelFits, isFalse);
    expect(r.steelLimitMm2, closeTo(3000, 1));
    expect(r.steelProvidedMm2, greaterThan(9000));
    expect(r.flexureOk, isFalse);
    expect(r.review, contains('cannot be reinforced'));
    expect(r.review, contains('Enlarge the section'));
  });

  test('a T section is designed on cl 6-3-1-8 width, and [4-8] is checked', () {
    // cl ٤-٢-١-٢-٤-هـ (printed p.4-9): the width is 6-3-1-8's, and Eq [4-8] is
    // the clause's own capacity with the web neglected. 250 web, t_f 150,
    // d 559, fcu 30, B 1090 by L2/5.
    final r = designBeam(
      width: 250,
      depth: 600,
      fcu: 30,
      fy: 420,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 1000,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 0,
      flangeWidth: 1200, // the sheet's rule
      flangeLimitMm: 1090, // cl 6-3-1-8
      flangeThicknessMm: 150,
    );
    // 0.67 * 20 * 1090 * 150 * (559 - 75) / 1e6
    expect(r.muFlange48Knm, closeTo(1060.4, 0.5));
    expect(r.flange48Ok, isTrue);
    // Past it, [4-8] governs and the face is not OK even though the block
    // model, counting the web, would carry it.
    final over = designBeam(
      width: 250,
      depth: 600,
      fcu: 30,
      fy: 420,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 1150,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 0,
      flangeWidth: 1200,
      flangeLimitMm: 1090,
      flangeThicknessMm: 150,
    );
    expect(over.flange48Ok, isFalse);
    expect(over.flexureOk, isFalse);
  });

  test('the tie spacing over compression steel is 15 d_b of the compressed '
      'bar, and only when it bites', () {
    BeamResult beam(double topBar) => designBeam(
      width: 250,
      depth: 600,
      fcu: 30,
      fy: 420,
      cover: 25,
      bottomBar: 16,
      topBar: topBar,
      stirrup: 8,
      muPos: 300,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 40,
    );
    // T12 compressed bar: 15 x 12 = 180 against a shear spacing of 200.
    final thin = beam(12);
    expect(thin.asPrimePos, greaterThan(0));
    expect(thin.compressionStirrupLimitMm, closeTo(180, 1e-9));
    expect(thin.sSupport, closeTo(180, 1e-9));
    // T16: 240, so the shear spacing stands.
    final fat = beam(16);
    expect(fat.compressionStirrupLimitMm, closeTo(240, 1e-9));
    expect(fat.sSupport, closeTo(200, 1e-9));
    // A section with no compression steel carries no such limit.
    final singly = designBeam(
      width: 250,
      depth: 600,
      fcu: 30,
      fy: 420,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 150,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 40,
    );
    expect(singly.compressionStirrupLimitMm, 0);
  });

  test('the hogging face is designed on its own depth, and both faces carry '
      'their own steel', () {
    // 250 x 400, fy 400, cover 25, T16/T16/T8: dT = 400 - 25 - 8 - 16 - 12.5 =
    // 338.5, and the compression steel for a hogging moment sits at the bottom,
    // d' = 25 + 8 + 8 = 41. Mu,lim at that depth is 85.69 kN.m.
    final r = designBeam(
      width: 250,
      depth: 400,
      fcu: 30,
      fy: 400,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 0,
      muNegLeft: 150,
      muNegRight: 150,
      qSupport: 20,
    );
    expect(r.muLimTop, closeTo(85.69, 0.1));
    // As = 834.6 in the concrete + A's 621.5 = 1456.1, on the top face.
    expect(r.asNegLeft, closeTo(1456.1, 1.0));
    expect(r.asPrimeNegLeft, closeTo(621.5, 1.0));
    expect(r.asPrimeNegRight, closeTo(621.5, 1.0));
    // d'/d = 41/338.5 = 0.121, so item 1 is not waived; the strain delivers
    // 372.9 N/mm2 against f_y/gamma_s 347.8, so it holds.
    expect(r.doublyOk, isTrue);
    expect(r.doublyNote, contains('hogging left face'));
    expect(r.doublyNote, contains('p.4-9 item 1'));
    expect(r.flexureOk, isTrue);
    // Nothing was added to the sagging face: this beam has no sagging moment.
    expect(r.asPrimePos, 0);
  });

  test('the two hogging faces are separate designs', () {
    final r = designBeam(
      width: 250,
      depth: 400,
      fcu: 30,
      fy: 400,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 0,
      muNegLeft: 150,
      muNegRight: 0,
      qSupport: 20,
    );
    expect(r.asPrimeNegLeft, greaterThan(0));
    expect(r.asPrimeNegRight, 0);
    expect(r.doublyNote, contains('hogging left face'));
    expect(r.doublyNote.contains('hogging right face'), isFalse);
  });

  // ---- the three defects found on 26 Dec, one test each -------------------
  //
  // Each one fails if the fix is reverted: the value asserted is the number the
  // correct rule produces, and the wrong rule produces a different one.

  test('the hogging face floor is the minimum at dT, not the sagging face\'s dB',
      () {
    // A 300 x 600 with the top layer at dT = 528.5 and the bottom at
    // dB = 549.0: the two faces do not share an effective depth, so they cannot
    // share a floor.
    final r = designBeam(
      width: 300,
      depth: 600,
      fcu: 25,
      fy: 420,
      cover: 35,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      mildSteel: false,
      muPos: 40,
      muNegLeft: 70,
      muNegRight: 70,
      qSupport: 0,
    );
    const fcd = 0.67 * 25 / 1.5;
    const fyd = 420 / 1.15;
    double floorAt(double d) => beamAsMinMm2(
          widthMm: 300,
          effectiveDepthMm: d,
          depthMm: 600,
          fcu: 25,
          fy: 420,
          asFlexMm2: flexureAs(70, d, fcd, fyd, b: 300),
          mildSteel: false,
        ).mm2;
    expect(r.dTop, lessThan(r.dBottom), reason: 'the top face is the shallower');
    final atTop = floorAt(r.dTop);
    final atBottom = floorAt(r.dBottom);
    expect(atTop, isNot(closeTo(atBottom, 1e-6)),
        reason: 'the two faces must not share a floor');
    // No floor at all: the raw flexural steel, which is what the normal path
    // returned before.
    expect(r.asNegLeft,
        greaterThan(flexureAs(70, r.dTop, fcd, fyd, b: 300) + 1e-6),
        reason: 'the hogging face had no minimum at all');
    expect(r.asNegLeft, closeTo(atTop, 1e-6),
        reason: 'the floor must be computed at dT, not at dB');
    expect(r.asNegRight, closeTo(atTop, 1e-6));
  });

  test('item 2 takes 15 d_b of the compressed bar on each face', () {
    // Hogging only: the compressed bar is the bottom one, and before this the
    // beam had no item 2 limit at all (it keyed off the sagging compression
    // steel alone).
    final hog = designBeam(
      width: 300,
      depth: 600,
      fcu: 25,
      fy: 420,
      cover: 35,
      bottomBar: 20,
      topBar: 16,
      stirrup: 8,
      muPos: 40,
      muNegLeft: 250,
      muNegRight: 250,
      qSupport: 0,
    );
    expect(hog.compressionStirrupLimitMm, closeTo(15 * 20, 1e-9),
        reason: 'the hogging face holds its compression steel at the bottom');

    // Sagging only: the compressed bar is the top one.
    final sag = designBeam(
      width: 300,
      depth: 600,
      fcu: 25,
      fy: 420,
      cover: 35,
      bottomBar: 20,
      topBar: 16,
      stirrup: 8,
      muPos: 250,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 0,
    );
    expect(sag.compressionStirrupLimitMm, closeTo(15 * 16, 1e-9));

    // Both faces: the smallest governs.
    final both = designBeam(
      width: 300,
      depth: 600,
      fcu: 25,
      fy: 420,
      cover: 35,
      bottomBar: 20,
      topBar: 16,
      stirrup: 8,
      muPos: 250,
      muNegLeft: 250,
      muNegRight: 250,
      qSupport: 0,
    );
    expect(both.compressionStirrupLimitMm, closeTo(15 * 16, 1e-9));
  });

  test('a grade outside the printed rows is a REVIEW with a reason', () {
    final r = designBeam(
      width: 300,
      depth: 600,
      fcu: 25,
      fy: 800,
      cover: 35,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 100,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 0,
      clearSpanM: 6,
    );
    expect(rMaxRowFor(800).unsupported, isTrue);
    expect(rMaxRowFor(800).fy, 700, reason: 'the row used is the end row');
    expect(r.review, contains('outside the rows'));
    expect(r.review, contains('800'));
    expect(r.review, contains('700'));
    // A printed grade is not a review.
    final ok = designBeam(
      width: 300,
      depth: 600,
      fcu: 25,
      fy: 420,
      cover: 35,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: 100,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 0,
      clearSpanM: 6,
    );
    expect(ok.review ?? '', isNot(contains('outside the rows')));
  });
}
