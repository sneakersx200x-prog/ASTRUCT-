// The stirrup's legs, and the two engines that design beams.
//
// The section search takes its legs from the width: cl 4-2-2-1-6-b, a web
// 400 mm or wider is detailed with four branches, not two. The panelled-beam
// engine had a fixed two-leg stirrup written into Eq [4-34]'s A_st, so the same
// 500 mm beam came out of it with half the steel crossing the crack - and the
// spacing it printed was the spacing a two-leg stirrup needs, not the one the
// section is detailed with.
//
// The test is the agreement: one beam, two engines, one leg count. It falls if
// either engine answers 2 for a 500 mm web, which is the state this fixes.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/design/beam/panelled_beams.dart';
import 'package:astruct/engine/input/tools/stirrup_legs.dart';
import 'package:astruct/engine/results/check.dart';
import '../fixtures/cover_fixture.dart';

/// The section search's answer for a beam at 6 m carrying 40 kN/m.
double _mainEngineLegs({double widthMm = 500}) => designBeamLine(
  ContinuousBeam([BeamSpan(lengthM: 6, wKnm: 40)]).solve(),
  BeamDesignInputs(coverMm: testCoverMm, fcu: 30, fy: 420, widthMm: widthMm),
)!.stirrupLegs;

PanelledBeamDesign _panelled({
  double beamWidthMm = 500,
  double beamDepthMm = 700,
  double spanM = 6,
  double wAverageKnm2 = 12,
}) => panelledBeamFor(
        nominalMaxAggMm: 20,
  wAverageKnm2: wAverageKnm2,
  share: 1,
  spacingM: 4,
  spanM: spanM,
  otherSpacingM: 6,
  slabThicknessMm: 140,
  beamWidthMm: beamWidthMm,
  beamDepthMm: beamDepthMm,
  coverMm: testCoverMm,
  barMm: 20,
  fcu: 30,
  fy: 420,
)!;

void main() {
  test('the rule itself: 400 mm and wider is four legs, below is two', () {
    // cl 4-2-2-1-6-b, and the boundary is the clause's: 399 is two, 400 is four.
    expect(stirrupLegsForWidth(250), 2);
    expect(stirrupLegsForWidth(399), 2);
    expect(stirrupLegsForWidth(400), 4);
    expect(stirrupLegsForWidth(500), 4);
    expect(stirrupLegsForWidth(600), 4);
  });

  test('a web wider than the beam is deep gets four legs under the 400 line', () {
    // cl 4-2-2-1-6-ب prints two conditions joined by "or": a web 400 mm or
    // wider, **or** a web wider than the beam is deep. A 300 x 250 beam meets
    // the second and not the first. A width-only reading gave it two legs and
    // the row read as detailed, which is short shear steel on a beam that is
    // wider than it is deep.
    expect(stirrupLegsForWidth(300, depthMm: 250), 4);
    expect(stirrupLegsForWidth(250, depthMm: 250), 2);
    expect(stirrupLegsForWidth(300, depthMm: 600), 2);
    expect(stirrupLegsForWidth(400, depthMm: 900), 4);
  });

  test('a 500 mm beam gets four legs from both engines', () {
    // The section search widens this beam to 600 mm, and a 600 mm web is four
    // legs; the panelled engine is asked for the same 500 mm web the report
    // named. Both are above the clause's 400 mm line, so both answer four.
    final panel = _panelled().stirrupLegs;
    expect(panel, 4, reason: 'the panelled engine still has a two-leg stirrup');
    expect(panel, isNot(2));
    final heavy = designBeamLine(
      ContinuousBeam([BeamSpan(lengthM: 8, wKnm: 160)]).solve(),
      const BeamDesignInputs(coverMm: testCoverMm, fcu: 30, fy: 420, widthMm: 500),
    )!;
    expect(heavy.widthMm, greaterThanOrEqualTo(400));
    expect(heavy.stirrupLegs, stirrupLegsForWidth(heavy.widthMm));
    expect(heavy.stirrupLegs, 4);
    expect(heavy.stirrupLegs, isNot(2));
    expect(heavy.stirrupLegs, panel);
    // And the panelled engine at the width the search reached answers the same.
    expect(_panelled(beamWidthMm: 600).stirrupLegs, heavy.stirrupLegs);
  });

  test('a narrow beam still gets two legs from both engines', () {
    // The rule is the clause's floor, not "always four": a 250 mm web keeps its
    // single closed link, and the two engines agree there too.
    final main = _mainEngineLegs(widthMm: 250);
    final panel = _panelled(beamWidthMm: 250, beamDepthMm: 600).stirrupLegs;
    expect(main, 2);
    expect(panel, 2);
    expect(main, panel);
  });

  test('the spacing the panel prints is the four-leg spacing', () {
    // Eq [4-34]: s = A_st (fy/gammaS) / (b q_su), and A_st is the legs. On the
    // same beam the four-leg area is twice the two-leg area, so the spacing the
    // panel prints has to be twice what a two-leg stirrup would give - and it
    // has to be the number the steel allows, not the one the old constant did.
    final d = _panelled(
      beamWidthMm: 500,
      beamDepthMm: 900,
      spanM: 8,
      wAverageKnm2: 40,
    );
    expect(d.qSu, greaterThan(0));
    const barArea = 3.141592653589793 * 8 * 8 / 4;
    final twoLegSpacing = 2 * barArea * (420 / 1.15) / (500 * d.qSu);
    final fourLegSpacing = 4 * barArea * (420 / 1.15) / (500 * d.qSu);
    expect(d.stirrupSpacingMm, closeTo(fourLegSpacing, 1e-9));
    expect(d.stirrupSpacingMm, closeTo(2 * twoLegSpacing, 1e-9));
  });

  test('a layer with more bars than legs is named, with both numbers', () {
    // A 500 mm web has four legs. The engine's own minimum steel at its own
    // 16 mm bar puts five bars in one layer, so the layer is not on a leg each:
    // the check says REVIEW and prints the two numbers, rather than passing
    // silently on a layout the stirrup does not cover.
    final d = _panelled(beamWidthMm: 500, beamDepthMm: 700);
    expect(d.stirrupLegs, 4);
    expect(d.legsCheck.verdict, CheckVerdict.review);
    // The name names both sides: the value is bars in the layer and the
    // limit is legs. The old name read "legs cover the layer" beside
    // `4 / 2 legs`, which printed as four legs against two.
    expect(d.legsCheck.nameKey, 'Stirrup legs per bar in the layer');
    expect(d.legsCheck.nameKey.toLowerCase(), contains('leg'));
    expect(d.legsCheck.nameKey.toLowerCase(), contains('bar'));
    // The note carries each unit once, and the check's own unit stays the
    // limit's: the value is counted in the layer, the limit in legs.
    expect('legs'.allMatches(d.legsCheck.noteEn.toLowerCase()).length, 1);
    expect(d.legsCheck.unit, 'legs');
    expect(d.legsCheck.limit, 4);
    expect(d.legsCheck.value, greaterThan(4));
    expect(d.legsCheck.noteEn, contains('bars per layer'));
  });
}
