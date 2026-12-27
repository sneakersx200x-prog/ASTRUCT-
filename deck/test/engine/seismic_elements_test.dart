// 6-8-3-6 and 6-8-3-7 on printed p.6-93, with Eq [6-66] on p.6-94.
//
// The guide described both clauses and the engine implemented neither, so the
// guide promised more than the code did. These are the two rows that close that.
//
// 6-8-3-7's ratio is clear span over total depth. (أ) covers 4 and above - the
// beam meets 6-8-3-1 - and (ب) covers 2 and below, two intersecting groups of
// diagonal reinforcement as figure 6-44 draws them. Between the two the clause
// leaves the choice to the engineer, so the engine refuses that range with the
// ratio and the two limits instead of assigning it to one side.
//
// The diagonal shear is Eq [6-66]:
//   q_u = (2 A_sd / (b d)) (f_y / gamma_s) sin(alpha)
// capped at 0.7 sqrt(f_cu / gamma_c). Inverted for the steel at 45 degrees,
// b = 250, d = 500, fcu 30, fy 400, gamma_s 1.15, q_u = 1.0 N/mm2:
//   A_sd = 1.0 * 250 * 500 * 1.15 / (2 * 400 * 0.70711) = 254.14 mm2 a group
//   a group is four bars, so 63.54 mm2 a bar -> T10 (78.54 mm2)
//   the ceiling is 0.7 sqrt(30/1.5) = 3.1305 N/mm2

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/seismic/seismic_elements.dart';
import 'package:astruct/engine/input/tools/outcome.dart';

Outcome<CouplingBeamDesign> _beam({
  double clearSpanMm = 1500,
  double depthMm = 1000,
  double shearKN = 125,
  double fcu = 30,
  double fy = 400,
  double widthMm = 250,
}) => designCouplingBeam(
  clearSpanMm: clearSpanMm,
  totalDepthMm: depthMm,
  widthMm: widthMm,
  fcu: fcu,
  fy: fy,
  shearKN: shearKN,
);

void main() {
  test('a ratio of 4 and above is the 6-8-3-1 branch', () {
    final o = _beam(clearSpanMm: 4000, depthMm: 1000);
    switch (o) {
      case Settled(:final value):
        expect(value.ratio, 4.0);
        expect(value.branch, CouplingBranch.beamOf6831);
        expect(value.notes.single, contains('6-8-3-1'));
      case Refused():
        fail('a ratio of exactly 4 is branch (أ)');
    }
  });

  test('a ratio of 2 and below is the diagonal groups', () {
    final o = _beam(clearSpanMm: 1500, depthMm: 1000, shearKN: 125);
    switch (o) {
      case Settled(:final value):
        expect(value.ratio, 1.5);
        expect(value.branch, CouplingBranch.diagonalGroups);
        // q_u = 125000 / (250 * 1000) = 0.5 N/mm2
        expect(value.qDemandMPa, closeTo(0.5, 1e-12));
        // A_sd = 0.5 * 250 * 1000 * 1.15 / (2 * 400 * sin45)
        const sin45 = 0.7071067811865476;
        expect(
          value.diagonalAreaPerGroupMm2,
          closeTo(0.5 * 250 * 1000 * 1.15 / (2 * 400 * sin45), 1e-6),
        );
        expect(value.barsPerGroup, 4);
        expect(value.barDiameterMm, greaterThan(0));
        // 0.7 sqrt(30/1.5) = 0.7 sqrt(20) = 3.1305 N/mm2.
        expect(value.qCapMPa, closeTo(0.7 * _sqrt(20), 1e-9));
      case Refused():
        fail('a ratio of 1.5 is branch (ب)');
    }
  });

  test('the middle range is refused with the ratio and both limits', () {
    final o = _beam(clearSpanMm: 3000, depthMm: 1000);
    switch (o) {
      case Settled():
        fail('a ratio of 3 is neither branch');
      case Refused(:final code, :final numbers, :final detail):
        expect(code, RefusalCode.outsideRange);
        expect(numbers[RefusalKeys.actual], 3.0);
        expect(numbers[RefusalKeys.limit], 2);
        expect(numbers['upperLimit'], 4);
        expect(detail, contains('6-8-3-1'));
    }
  });

  test('a shear above the clause ceiling is refused, not detailed', () {
    // 0.7 sqrt(30/1.5) = 3.1305 N/mm2; ask for 4.
    final o = _beam(clearSpanMm: 1500, depthMm: 1000, shearKN: 1000);
    switch (o) {
      case Settled():
        fail('4 N/mm2 is above the ceiling');
      case Refused(:final code, :final numbers, :final detail):
        expect(code, RefusalCode.notEnoughCapacity);
        expect(numbers[RefusalKeys.provided], closeTo(3.1305, 1e-3));
        expect(numbers[RefusalKeys.required], closeTo(4.0, 1e-9));
        expect(detail, contains('6-66'));
    }
  });

  test('a coupling beam with no dimensions is refused by name', () {
    final o = designCouplingBeam(
      clearSpanMm: 0,
      totalDepthMm: 0,
      widthMm: 0,
      fcu: 30,
      fy: 400,
      shearKN: 100,
    );
    expect(o, isA<Refused<CouplingBeamDesign>>());
    switch (o) {
      case Refused(:final code):
        expect(code, RefusalCode.missingInputs);
      case Settled():
        fail('no dimensions is no design');
    }
  });

  test('6-8-3-6 asks three things and says which are met', () {
    final none = nonSeismicElement(
      ductilityStated: false,
      designedForDisplacement: false,
      hingeTiesDetailed: false,
    );
    expect(none.complete, isFalse);
    expect(none.rows, hasLength(3));
    expect(none.rows[0], contains('(أ)'));
    expect(none.rows[0], contains('not stated'));
    expect(none.rows[1], contains('(ب)'));
    expect(none.rows[2], contains('6-8-2-2-2'));

    final all = nonSeismicElement(
      ductilityStated: true,
      designedForDisplacement: true,
      hingeTiesDetailed: true,
    );
    expect(all.complete, isTrue);
    expect(all.rows[0], contains('stated'));
  });
}

double _sqrt(double v) {
  var x = v;
  for (var i = 0; i < 60; i++) {
    x = 0.5 * (x + v / x);
  }
  return x;
}
