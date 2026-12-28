// Anchorage sizes the bar, not the pad.
//
// cl. 6-7-1 (p.6-69) sizes the footing on 300 mm, the column section, punching
// and shear, and the depth those ask for plus the cover and the bar; cl.
// 4-2-5-1 (ج) sizes the DOWEL. A footing made thicker to satisfy a dowel's
// development length is one clause applied to the subject of another: 40 phi +
// cover + bar is 714 mm on a 16 mm column bar, and a design that takes the
// larger of the two hands back a pad 164 mm deeper than any check asked for.
//
// What the app does instead, and what these tests hold: the thickness comes
// from 6-7-1 alone, and a dowel that needs more embedment than the pad gives it
// gets a bent tail, stated on the row - not a deeper pad.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';

FootingInput _interior({double puKN = 1000}) => FootingInput(
  code: 'T1',
  type: FootingType.interior,
  puKN: puKN,
  deadKN: null,
  columnBMm: 400,
  columnHMm: 400,
  mxKNm: 0,
  myKNm: 0,
);

FootingsConfig _config({double columnBarMm = 16}) => FootingsConfig(
qAllow: 250,
  foundingDepth: 1.5,
  fcu: 25,
  fy: 400,
  serviceRatio: 1.4,
  columnBarMm: columnBarMm,
      soilDensity: 18,
      concreteDensity: 25,
    );

FootingResult _design({double puKN = 1000, double columnBarMm = 16}) {
  final d = FootingsDesign(
    _config(columnBarMm: columnBarMm),
    [_interior(puKN: puKN)],
  );
  expect(d.missing, isEmpty, reason: d.missing.join(' | '));
  return d.results.single;
}

void main() {
  test('the thickness is the one 6-7-1 asks for, not the dowel length', () {
    final r = _design();
    final c = _config();
    // 6-7-1: the depth punching, shear and flexure ask for, plus the cover and
    // the bar, rounded up to the 50 mm step; the 300 mm floor and the column's
    // own side are the other candidates.
    final fromStrength = (r.dRequired + c.coverMm + c.barDepthMm) / 50;
    final expected =
        (fromStrength.ceilToDouble() * 50) > 300 ? fromStrength.ceilToDouble() * 50 : 300.0;
    expect(
      r.thicknessMm,
      math.max(expected, 400),
      reason: 'the pad is sized on its checks and the column, not on a bar',
    );
    // And it is nowhere near 40 phi + cover + bar, which is what a pad that let
    // the dowel size it would come out at.
    final dowelPad = c.dowelCompressionMm + c.coverMm + c.barDepthMm;
    expect(dowelPad, 714, reason: 'the number this rule keeps out of the size');
    expect(
      r.thicknessMm,
      lessThan(dowelPad),
      reason: 'the pad is not made deeper to develop a dowel',
    );
  });

  test('the five-storey deepest footing is 550, not 714', () {
    // The case that raised the question: a 2600 kN interior column on a 500 mm
    // column, punching 439.8 mm deep. 6-7-1 gives 439.8 + 50 + 24 = 513.8,
    // rounded up to the 50 mm step = 550. The dowel's 40 phi + cover + bar is
    // 714, and a pad that took the larger of the two would be 164 mm deeper
    // than any check asked for.
    final c = FootingsConfig(
qAllow: 250,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 420,
      serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );
    final r = FootingsDesign(c, [
      const FootingInput(
        code: 'C5',
        type: FootingType.interior,
        puKN: 2600,
        deadKN: null,
        columnBMm: 500,
        columnHMm: 500,
        mxKNm: 0,
        myKNm: 0,
      ),
    ]).results.single;
    expect(r.dPunching, closeTo(439.8, 0.5));
    expect(r.thicknessMm, 550);
    expect(
      c.dowelCompressionMm + c.coverMm + c.barDepthMm,
      714,
      reason: 'the dowel length that must not become the thickness',
    );
    expect(r.thicknessMm, isNot(714));
    expect(r.dowelTailMm, greaterThan(0), reason: 'the dowel is bent, not the pad');
  });

  test('a longer dowel changes the tail the detail states, not the pad', () {
    final short = _design(columnBarMm: 16);
    final long = _design(columnBarMm: 20);
    expect(
      long.thicknessMm,
      short.thicknessMm,
      reason: 'a 20 mm column bar is a longer dowel, not a deeper footing',
    );
    expect(
      long.requiredEmbedmentMm,
      greaterThan(short.requiredEmbedmentMm),
      reason: 'the dowel it needs did grow with the bar',
    );
    expect(
      long.dowelTailMm,
      greaterThan(short.dowelTailMm),
      reason: 'the extra length is a tail the detail states',
    );
    expect(long.dowelBent, isTrue);
  });

  test('the row says anchorage did not set the depth', () {
    final r = _design();
    // The governing requirement is one of the checks or the floor - never the
    // dowel, because the dowel is not a candidate for the pad's thickness.
    expect(
      r.thicknessGoverns,
      isNot(equals('anchorage')),
      reason: 'cl. 4-2-5-1 (ج) sizes the bar, not the pad',
    );
  });
}
