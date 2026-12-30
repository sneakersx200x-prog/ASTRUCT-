// The two wall clauses whose answer is a state and not a number.
//
// 6-8-3-6 (printed p.6-93) asks for a minimum ductility, a design for the
// moments and shears the lateral displacement produces, and transverse ties for
// a plastic hinge. None of the three is arithmetic, so the engine's answer is a
// state - محقق / غير محقق / مش محدد - and the row has to say it is a condition.
// The state is not one state: a wall taken as part of the seismic system is
// outside the clause, a wall nobody has classified is undetermined, and a wall
// stated as outside the system is the one the clause is about.
//
// 6-8-3-7 (p.6-93, items ج and د on p.6-94) does print numbers: the ratio of
// clear span to total depth divides the beams at 4 and at 2, both ends
// inclusive, and on the diagonal route each set is not fewer than four bars and
// q_u of equation 6-66 is not above 0.7 sqrt(f_cu / gamma_c).
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/walls/wall_clauses.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;

const _config = WallConfig(
  fcu: 25,
  fy: 400,
  fcd: 12.5,
  dc: 16,
  dcs: 8,
  ka: 0.85,
  cbd: 1.0,
  cover: 25,
);

const _wall = WallInput(
  id: 'W1',
  t: 200,
  length: 3000,
  height: 3000,
  lf: 3000,
  bracing: 1,
  support: 1,
  qU: 20,
  exposureSection: ExposureSection.second,
  fireMin: 0,
  rhoPct: 0.3,
  puKn: 500,
  m2Knm: 0,
  m1Knm: 0,
  k: 1.0,
  huMm: 2700,
  barDiaMm: 12,
  barSpacingMm: 200,
  hBarDiaMm: 12,
  hBarSpacingMm: 200,
  endBarCount: 4,
  endBarDiaMm: 16,
);

CouplingBeam _coupling({
  double? span,
  double? depth,
  int? bars,
  double? area,
  double? width,
  double? effDepth,
  double? angle,
  double fcu = 25,
}) => CouplingBeam.of(
  clearSpanMm: span,
  totalDepthMm: depth,
  diagonalBarsPerSet: bars,
  diagonalSetAreaMm2: area,
  angleDeg: angle,
  beamWidthMm: width,
  effectiveDepthMm: effDepth,
  fy: 400,
  fcu: fcu,
  gammaC: 1.5,
);

void main() {
  test('6-8-3-6: the state follows the wall, and it is never a number', () {
    // Nobody said whether the wall is part of the seismic system: the clause
    // cannot be said to apply or not, and the state is the input's, not the
    // wall's.
    final unknown = NonSeismicElement.of(seismicWall: null);
    expect(unknown.state, ClauseState.undetermined);
    expect(unknown.state.ar, 'مش محدد');

    // A wall in the system is not what the clause is about.
    final inside = NonSeismicElement.of(seismicWall: true);
    expect(inside.state, ClauseState.notApplicable);
    expect(inside.state.ar, 'مش منطبق');

    // A wall outside the system is, and the engine has verified none of the
    // three demands - so not verified, which is not the same as a defect.
    final outside = NonSeismicElement.of(seismicWall: false);
    expect(outside.state, ClauseState.notMet);
    expect(outside.state.ar, 'غير محقق');

    // The three demands are the clause's own, in its order: ductility, a design
    // for the displacement forces, and the ties for the plastic hinge.
    expect(outside.demands.length, 3);
    expect(outside.demands[0], startsWith('أ.'));
    expect(outside.demands[1], startsWith('ب.'));
    expect(outside.demands[2], startsWith('ج.'));
    expect(outside.demands[2], contains('6-8-2-2-2'));
  });

  test('6-8-3-7: the ratio picks the route, and 4 and 2 belong to both sides',
      () {
    // «تساوي أو تزيد على 4» and «تساوي أو تقل عن 2»: the ends are inclusive, so
    // a beam at exactly 4 is on the beams route and one at exactly 2 is on the
    // diagonal route. A strict comparison would move both to the middle.
    expect(_coupling(span: 3000, depth: 600).route, CouplingRoute.beams);
    expect(_coupling(span: 2400, depth: 600).ratio, closeTo(4.0, 1e-12));
    expect(_coupling(span: 2400, depth: 600).route, CouplingRoute.beams);

    expect(_coupling(span: 1200, depth: 600).ratio, closeTo(2.0, 1e-12));
    expect(_coupling(span: 1200, depth: 600).route, CouplingRoute.diagonal);

    // Between the two, item ج on p.6-94 lets the beam take either route.
    expect(_coupling(span: 1500, depth: 600).route, CouplingRoute.either);

    // With no span and no depth there is no route to pick, and the row asks for
    // the two numbers by name instead of assuming them.
    final unknown = _coupling();
    expect(unknown.route, CouplingRoute.undetermined);
    expect(unknown.ratio, isNull);
    expect(unknown.missing.length, greaterThanOrEqualTo(2));
    expect(unknown.missing[0], contains('البحر الخالص'));
    expect(unknown.missing[1], contains('السمك'));
  });

  test('6-8-3-7: four bars a set, and q_u of equation 6-66 against its cap', () {
    // q_u = (2 A_sd / (b d)) f_y sin(alpha), the 2 counting the two crossing
    // sets, so A_sd is the area of ONE set: 4 T14 is 628 mm2.
    final over = _coupling(
      span: 1200,
      depth: 600,
      bars: 4,
      area: 628,
      width: 200,
      effDepth: 460,
      angle: 45,
    );
    // Equation 6-66, printed p.6-94: q_u = (2 A_sd / (b d)) (f_y / gamma_s)
    // sin(alpha). The gamma_s was missing here and in the engine, so this
    // expectation pinned 3.86 where the paper gives 3.86 / 1.15 = 3.36 - a test
    // that recomputed the engine's own formula could not see it.
    const expectedQ =
        2 * 628 / (200 * 460) * (400 / 1.15) * 0.7071067811865476;
    expect(over.qU, closeTo(expectedQ, 1e-9));
    expect(over.qCap, closeTo(0.7 * math.sqrt(25 / 1.5), 1e-9));
    // 3.36 N/mm2 against a cap of 2.86: the section is over, and the row is a
    // failure rather than a blank.
    expect(over.qU! > over.qCap!, isTrue);
    expect(over.qOk, isFalse);
    expect(over.barsOk, isTrue);

    // Less diagonal steel is under the cap.
    final under = _coupling(
      span: 1200,
      depth: 600,
      bars: 4,
      area: 300,
      width: 200,
      effDepth: 460,
      angle: 45,
    );
    expect(under.qOk, isTrue);

    // Three bars in a set is under the four the clause prints, whatever q_u
    // says.
    final three = _coupling(span: 1200, depth: 600, bars: 3, area: 300);
    expect(three.barsOk, isFalse);

    // Without the four numbers q_u is not half-computed: it is absent, and the
    // row names what it needs.
    final partial = _coupling(span: 1200, depth: 600, bars: 4, area: 628);
    expect(partial.qU, isNull);
    expect(partial.qOk, isNull);
    expect(partial.missing.join(' '), contains('العمق الفعال'));
  });

  test('the design carries both rows, and each one states its own state', () {
    Check row(WallDesign d, String id) => d.checks.firstWhere((c) => c.id == id);

    // A wall nobody has classified: the 6-8-3-6 row is not computed and says
    // which input it is waiting for.
    final unknown = designWall(_wall, _config);
    expect(row(unknown, 'non_seismic_element').verdict, CheckVerdict.notComputed);
    expect(row(unknown, 'non_seismic_element').qualitative, isTrue);
    expect(row(unknown, 'non_seismic_element').noteAr, contains('مش محدد'));

    // Stated as outside the system: the clause is about this wall and none of
    // its three demands is verified here.
    final outside = designWall(
      const WallInput(
        id: 'W1',
        t: 200,
        length: 3000,
        height: 3000,
        lf: 3000,
        bracing: 1,
        support: 1,
        qU: 20,
        rhoPct: 0.3,
        puKn: 500,
        m2Knm: 0,
        m1Knm: 0,
        k: 1.0,
        seismicWall: false,
        huMm: 2700,
      ),
      _config,
    );
    expect(row(outside, 'non_seismic_element').verdict, CheckVerdict.review);
    expect(row(outside, 'non_seismic_element').noteAr, contains('غير محقق'));

    // A tie beam of 2000 / 600 = 3.33 is on neither end: either route is
    // allowed, so the row is a question and not a verdict.
    final either = designWall(
      const WallInput(
        id: 'W1',
        t: 200,
        length: 3000,
        height: 3000,
        lf: 3000,
        bracing: 1,
        support: 1,
        qU: 20,
        rhoPct: 0.3,
        puKn: 500,
        m2Knm: 0,
        m1Knm: 0,
        k: 1.0,
        couplingClearSpanMm: 2000,
        couplingTotalDepthMm: 600,
      ),
      _config,
    );
    expect(row(either, 'coupling_beams').verdict, CheckVerdict.review);
    expect(row(either, 'coupling_beams').noteAr, contains('3.33'));

    // The same beam at 4.0 is on the beams route, and this engine does not
    // design tie beams: NOT CHECKED, never a pass.
    final beams = designWall(
      const WallInput(
        id: 'W1',
        t: 200,
        length: 3000,
        height: 3000,
        lf: 3000,
        bracing: 1,
        support: 1,
        qU: 20,
        rhoPct: 0.3,
        puKn: 500,
        m2Knm: 0,
        m1Knm: 0,
        k: 1.0,
        couplingClearSpanMm: 2400,
        couplingTotalDepthMm: 600,
      ),
      _config,
    );
    expect(row(beams, 'coupling_beams').verdict, CheckVerdict.notChecked);

    // And with no beam entered the row is not computed, not a pass on a beam
    // nobody described.
    final none = designWall(_wall, _config);
    expect(row(none, 'coupling_beams').verdict, CheckVerdict.notComputed);
  });
}
