// The doubly reinforced beam: cl 4-2-1-2-4-د, printed p.4-8 (PDF 87), with the
// five conditions printed p.4-9 (PDF 88) of the 445-page ECP 203-2025 copy.
//
// Restored from the parked test that came in from a withdrawn branch
// (apps/mobile_app/test/pending/beam_doubly_test.dart.pending in the old app).
// Its four hand-worked cases A to D are kept, and so is the arithmetic that
// produced them:
//
//   Mu,max = kKlim (0.67 fcu/gc) b d^2
//   a,max  = 0.8 (c/d)lim d = d - sqrt(d^2 - 2 Mu,max/((0.67 fcu/gc) b))
//   As'    = (Mu - Mu,max) / ((fy/gs)(d - d'))
//   As     = ((0.67 fcu/gc) b a,max + As' fy/gs) / (fy/gs)
//   fs'    = 0.003 (x,max - d')/x,max * 200000,  x,max = a,max / 0.8
//
// Two of the reference numbers changed when this test was restored, and both
// changes are corrections, not preferences:
//
//  * Cases A (f_y 420) and D (f_y 500) were worked against a single limit -
//    0.223232, the f_y 400 row of Table 4-2 - so their Mu,max came out 186.96
//    and 323.06. The engine's limit is the grade's own row (k_limits.dart, one
//    limit, one rule, the same one the section search and the slabs use): at
//    420 it is 0.217248 and at 500 it is 0.205088, so Mu,max is 181.95 and
//    296.80. Using the 400 row on a 500-grade beam claims 27 kN.m more capacity
//    than the section has, which is compression steel the beam does not get.
//  * p.4-9 item 5's floor was written as 0.8 per cent of As. The clause's floor
//    is 10 per cent («في جميع الأحوال»), which is the reading both the old
//    engine and the clause record carry; 0.8 per cent was a misread.
//
// Every other number below is the parked test's own, and it still holds.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_engine.dart';
import 'package:astruct/engine/design/beam/doubly_reinforced.dart';
import 'package:astruct/engine/input/tools/k_limits.dart';

void main() {
  test('Table 4-1 and 4-2 print the limit c/d per grade', () {
    expect(kTable41.length, 7);
    expect(kTable42.length, 7);
    expect(kTable41[0].fy, 240);
    expect(kTable41[3].fy, 420);
    expect(kTable41[3].cmaxOverD, 0.41);
    expect(kTable42[3].cmaxOverD, 0.31);
    // Between printed grades the row is interpolated the way the table is read
    // between its own rows: 360 sits 20% of the way from 350 to 400.
    expect(rMaxRowFor(360, redistribution: false).cmaxOverD, closeTo(0.444, 1e-9));
    expect(rMaxRowFor(360).cmaxOverD, closeTo(0.344, 1e-9));
    // A grade outside the printed rows is clamped to the end row.
    expect(rMaxRowFor(200).fy, 240);
    expect(rMaxRowFor(800).fy, 700);
  });

  test('the limit is the grade\'s own row, and the block stops at 0.8 c/d d', () {
    // kKlim at f_y 420 with redistribution: 0.8 x 0.31 = 0.248, and
    // 0.248 (1 - 0.124) = 0.217248. The block depth is 0.248 d, not 0.217 d.
    expect(kKlimFor(420), closeTo(0.217248, 1e-6));
    expect(kKlimFor(400), closeTo(0.223232, 1e-6));
    expect(kKlimFor(500), closeTo(0.205088, 1e-6));
    expect(blockDepthAtLimitMm(544, 420), closeTo(0.248 * 544, 1e-9));
    // The spec section 250 x 600, d 544, f_cu 30, f_y 420: Mu,max = 215.38 kN.m.
    // 269.22 is the c/d ratio used as if it were the coefficient; it is not a
    // limit this engine has, and this line is here so nobody restores it.
    final r = designDoublyReinforced(
        width: 250, d: 544, dPrime: 56, fcu: 30, fy: 420, muKnm: 250);
    expect(r.muMax, closeTo(215.38, 0.05));
    expect(r.aMax, closeTo(134.9, 0.2));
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
    // d'/d = 0.10 exactly: the p.4-9 waiver needs under 0.10, so the check stays.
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

  test('C: Mu under the limit stays singly reinforced on eq [4-1]', () {
    final r = designDoublyReinforced(
        width: 250, d: 500, dPrime: 50, fcu: 30, fy: 420, muKnm: 150);
    expect(r.doublyReinforced, isFalse);
    expect(r.asPrime, 0);
    expect(r.as, closeTo(912.13, 1.0));
    expect(r.notes.first, contains('under the singly reinforced limit'));
  });

  test('D: fy 500 always carries the strain check, and here it fails', () {
    final r = designDoublyReinforced(
        width: 300, d: 600, dPrime: 60, fcu: 30, fy: 500, muKnm: 700);
    expect(r.muMax, closeTo(296.80, 0.02));
    expect(r.asPrime, closeTo(1717.3, 0.5));
    expect(r.as, closeTo(3004.4, 1.0));
    expect(r.strainCheckRequired, isTrue);
    // The block stops at a_max = 139.2 mm, so x is 174.0 mm and the compression
    // steel reaches 393 MPa against f_yd 434.8: the moment Eq [4-6] assumes is
    // not developed, and the face is not OK.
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

  test('the switch is on, and a beam past the limit gets a section instead of '
      'the block at d', () {
    expect(kDoublyReinforcedSection, isTrue);
    // 250 x 600, fcu 30, fy 420, Mu 300: past the singly limit at dB 559
    // (227.44 kN.m), so before this unit the row carried a = d and the block's
    // steel with no compression steel at all.
    final r = designBeam(
      width: 250,
      depth: 600,
      fys: 240,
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
    expect(r.insideBalancedLimit, isTrue);
  });

  test('a beam inside the limit is untouched by the switch', () {
    final r = designBeam(
      width: 250,
      depth: 600,
      fys: 240,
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
    expect(r.insideBalancedLimit, isTrue);
  });

  test('a section the steel does not fit in is refused, not caveated', () {
    // 250 x 300, fy 400, Mu 400 kN.m: the two faces need 9866 mm2 against the
    // 3000 mm2 a 250 x 300 can hold. Before this ceiling the row returned that
    // steel as a design.
    final r = designBeam(
      width: 250,
      depth: 300,
      fys: 240,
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
    expect(r.insideBalancedLimit, isFalse);
    expect(r.review, contains('cannot be reinforced'));
    expect(r.review, contains('Enlarge the section'));
  });

  test('the hogging face is designed on its own depth, and both faces carry '
      'their own steel', () {
    // 250 x 400, fy 400, cover 25, T16/T16/T8: dT = 400 - 25 - 8 - 16 - 12.5 =
    // 338.5, and the compression steel for a hogging moment sits at the bottom,
    // d' = 25 + 8 + 8 = 41.
    final r = designBeam(
      width: 250,
      depth: 400,
      fys: 240,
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
    expect(r.doublyNote, contains('hogging left face'));
    expect(r.insideBalancedLimit, isTrue);
    // Nothing was added to the sagging face: this beam has no sagging moment.
    expect(r.asPrimePos, 0);
  });

  test('item 2 takes 15 d_b of the compressed bar on the face that has one', () {
    // Sagging only: the compressed bar is the top one, T16 -> 240 mm.
    final sag = designBeam(
      width: 300,
      depth: 600,
      fys: 240,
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
    expect(sag.asPrimePos, greaterThan(0));
    expect(sag.compressionStirrupLimitMm, closeTo(15 * 16, 1e-9));
    // A section with no compression steel carries no such limit.
    final singly = designBeam(
      width: 300,
      depth: 600,
      fys: 240,
          fcu: 25,
      fy: 420,
      cover: 35,
      bottomBar: 20,
      topBar: 16,
      stirrup: 8,
      muPos: 150,
      muNegLeft: 0,
      muNegRight: 0,
      qSupport: 0,
    );
    expect(singly.compressionStirrupLimitMm, 0);
  });
}
