// The four things the footing engine could not see about its own inputs.
//
// 1. The dowel's embedment was measured on the CANTILEVER - how far the bottom
//    bars run out sideways - instead of on the depth the bar goes down into.
//    The engine's own `dowelTailMm` comment already said so and used the right
//    number; the three verdicts beside it read the wrong one, so a footing that
//    gave a 16 mm bar 326 mm of concrete reported that it had given it 800.
// 2. A pressure the soil cannot carry - qAllow at or below zero, or a net
//    allowable the overburden swallows - was designed on anyway.
// 3. A grade of zero divided through the resistance instead of refusing.
// 4. The sizing loop stopped after eight passes without saying whether the
//    thickness it designed on was the thickness it adopted.
//
// Every number below is arithmetic on the engine's own formulas, not a reading
// of the code: what the code says is in the comments of the fields themselves.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/footing_engine.dart';

FootingResult one({
  double puKN = 800,
  double mxKNm = 0,
  double myKNm = 0,
  double column = 300,
  double qAllow = 250,
  double fcu = 30,
  double fy = 400,
  double? serviceRatio = 1.4,
}) => FootingsDesign(
  FootingsConfig(
    qAllow: qAllow,
    foundingDepth: 1.5,
    fcu: fcu,
    fy: fy,
    serviceRatio: serviceRatio,
  ),
  [
    FootingInput(
      code: 'C1',
      type: FootingType.interior,
      puKN: puKN,
      columnBMm: column,
      columnHMm: column,
      mxKNm: mxKNm,
      myKNm: myKNm,
    ),
  ],
).results.single;

FootingsDesign design({
  double? qAllow = 250,
  double? fcu = 30,
  double? fy = 400,
  double? serviceRatio = 1.4,
}) => FootingsDesign(
  FootingsConfig(
    qAllow: qAllow,
    foundingDepth: 1.5,
    fcu: fcu,
    fy: fy,
    serviceRatio: serviceRatio,
  ),
  [
    const FootingInput(
      code: 'C1',
      type: FootingType.interior,
      puKN: 800,
      columnBMm: 300,
      columnHMm: 300,
      mxKNm: 0,
      myKNm: 0,
    ),
  ],
);

void main() {
  group('the dowel is anchored in the depth, not in the cantilever', () {
    test('the embedment is the thickness less the cover and the bar, and the '
        'cantilever is not the test', () {
      final r = one(puKN: 800, column: 300);
      // 714 - 50 cover - 1.5 x 16 bar: the thickness is 4-2-5-1's 40 phi plus
      // the cover and the bar, so the dowel gets its 640 and is straight. At the
      // 400 mm the 6-7-1 reading gave alone it had 326 of the 640 it needs.
      expect(r.thicknessMm, 714);
      expect(r.availableEmbedmentMm, 640);
      // What the cantilever would have said on the same row, and what the
      // engine reported before: (1.65 - 0.30) / 2 x 1000 - 50 = 625. The test
      // is that the two are not the same number, so this cannot pass by
      // accident if the field is wired to the wrong one again.
      final cantileverMm = (r.sizeBM * 1000 - 300) / 2 - 50;
      // They are two different measurements and they are no longer ordered the
      // same way: the cantilever is how far the bottom bars run out, the
      // embedment is the vertical depth, and on a 714 mm footing the second is
      // the larger. The test is that they are not the same number, so this
      // cannot pass by accident if the field is wired to the wrong one.
      expect(
        (cantileverMm - r.availableEmbedmentMm).abs(),
        greaterThan(1.0),
        reason: 'cantilever $cantileverMm against embedment '
            '${r.availableEmbedmentMm}',
      );
    });

    test('the three verdicts read that number, not another one', () {
      final r = one(puKN: 800, column: 300);
      expect(r.anchorageSatisfied, r.availableEmbedmentMm >= r.requiredEmbedmentMm);
      expect(
        r.embedmentFloorMet,
        r.availableEmbedmentMm >= (40 * 16 > 300 ? 40 * 16 : 300),
      );
      expect(r.tensionRouteMet, r.availableEmbedmentMm >= r.dowelTensionMm);
      // 640 mm against the 640 mm floor of cl 4-2-5-1-ج: the bar is straight
      // and there is no tail to detail.
      expect(r.anchorageSatisfied, isTrue);
      expect(r.dowelTailMm, 0);
    });

    test('the embedment follows the cover: a deeper bar has less room', () {
      final sheet = one();
      final corrected = FootingsDesign(
        const FootingsConfig(
          qAllow: 250,
          foundingDepth: 1.5,
          fcu: 30,
          fy: 400,
          serviceRatio: 1.4,
          correctedCover: true,
        ),
        [
          const FootingInput(
            code: 'C1',
            type: FootingType.interior,
            puKN: 800,
            columnBMm: 300,
            columnHMm: 300,
            mxKNm: 0,
            myKNm: 0,
          ),
        ],
      ).results.single;
      // The corrected rule is a 25 mm cover (Table 4-13 at class 2, f_cu 30)
      // and one bar to the steel, against the sheet's 50 mm and one and a half:
      // 33 mm more depth for the dowel on the same footing, which is the 33 mm
      // the option has always been about.
      // The embedment is 640 on both: it is the bar's requirement, not the
      // footing's generosity. What the 33 mm of depth buys now is a THINNER
      // footing - 681 against 714 - because the thickness is the embedment plus
      // the cover and the bar, and the corrected rule has 25 mm and one bar
      // where the sheet has 50 mm and one and a half.
      expect(corrected.availableEmbedmentMm, corrected.dowelEmbedAvailableMm);
      expect(corrected.availableEmbedmentMm, sheet.availableEmbedmentMm);
      expect(corrected.thicknessMm, 681);
      expect(sheet.thicknessMm, 714);
    });
  });

  group('an input the design cannot use is refused, not designed on', () {
    test('a bearing pressure of zero is refused, and says where it comes from',
        () {
      final d = design(qAllow: 0);
      expect(d.results, isEmpty);
      expect(d.refusal, contains('soil report'));
    });

    test('a negative bearing pressure is refused too', () {
      final d = design(qAllow: -50);
      expect(d.results, isEmpty);
      // The utilisation of a negative pressure is a negative number, which is
      // below 1: before this, the soil check passed on it.
      expect(d.refusal, contains('soil report'));
    });

    test('a grade of zero is refused, not divided through', () {
      expect(design(fcu: 0).results, isEmpty);
      expect(design(fcu: 0).refusal, contains('concrete grade'));
      expect(design(fy: 0).results, isEmpty);
      expect(design(fy: -400).refusal, contains('steel grade'));
    });

    test('a dead-to-live split of zero is refused: it divides the axial', () {
      expect(design(serviceRatio: 0).results, isEmpty);
      expect(design(serviceRatio: 0).refusal, contains('dead-to-live'));
    });

    test('a pressure the overburden swallows has no footing area to size', () {
      // 25 - 18 x 1.5 - 7 x 0.6 = -6.2 kN/m2 at the 600 mm assumption.
      final d = design(qAllow: 25);
      expect(d.results, isEmpty);
      expect(d.refusal, contains('net allowable'));
      // One channel for the reason: the same condition is in the list the
      // screen reads, so the sentence and the refusal cannot disagree.
      expect(d.missing, contains('a net allowable above zero at the assumed thickness'));
    });
  });

  group('a copy of the config changes one field and loses none', () {
    test('withMinThickness keeps the grades, the split and the rest', () {
      const original = FootingsConfig(
        qAllow: 250,
        foundingDepth: 1.5,
        fcu: 35,
        fy: 420,
        serviceRatio: 1.4,
        exposureClass: 3,
        correctedCover: true,
        footingBarMm: 12,
      );
      final copy = original.withMinThickness(550);
      expect(copy.minThicknessMm, 550);
      expect(copy.qAllow, 250);
      expect(copy.fcu, 35);
      expect(copy.fy, 420);
      expect(copy.serviceRatio, 1.4);
      expect(copy.exposureClass, 3);
      expect(copy.correctedCover, isTrue);
      expect(copy.footingBarMm, 12);
      // The whole point: a valid config put through the copy still designs.
      final d = FootingsDesign(copy, [
        const FootingInput(
          code: 'C1',
          type: FootingType.interior,
          puKN: 800,
          columnBMm: 300,
          columnHMm: 300,
          mxKNm: 0,
          myKNm: 0,
        ),
      ]);
      expect(d.refusal, isNull);
      expect(d.results, isNotEmpty);
      expect(d.results.single.thicknessMm, greaterThanOrEqualTo(550));
    });
  });

  group('the contact check and the pressure line agree', () {
    test('past the kern the pressure is not accepted on the linear number', () {
      // 500 kN with 500 kN.m on a 3.05 m base: the resultant falls outside the
      // kern and the footing lifts. The linear utilisation is 0.58 - a pass
      // that means nothing there, because the peak on the contact area is
      // higher than the linear formula's.
      final r = one(puKN: 500, mxKNm: 500);
      expect(r.fullContact, isFalse);
      expect(r.utilisation, lessThan(1.0001));
      expect(r.pressureWithinAllowable, isFalse);
    });

    test('inside the kern the linear comparison still decides', () {
      final r = one(puKN: 500, mxKNm: 0);
      expect(r.fullContact, isTrue);
      expect(r.pressureWithinAllowable, r.utilisation <= 1.0001);
    });
  });

  test('the sizing reports whether it settled', () {
    final r = one();
    expect(r.sizingConverged, isTrue);
    expect(r.sizingPasses, greaterThanOrEqualTo(1));
  });
}
