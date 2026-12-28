// Torsion against the workbook's own cells and the tube formula, by hand.
//
// `torsion_engine.dart` is 1248 lines and had four tests on `deck-main` at
// `30c6355`, none of them pinning a number: the engine that decides the closed
// stirrups and the extra longitudinal steel of every beam had nothing checking
// that its arithmetic still produced the sheet's figures.
//
// This file pins the chain the engine computes, each number against the cell
// the engine says it came from:
//
//   a 250 x 500 beam, cover 25, stirrup phi 8, so the stirrup centreline is
//   x1 = 250 - 2(25 + 4) = 192 mm and y1 = 500 - 58 = 442 mm
//   A_oh = 192 x 442 = 84864 mm2                     Beams!DA8
//   p_h  = 2 (192 + 442) = 1268 mm                    Beams!DB8
//   t_e  = A_oh / p_h = 66.927444795 mm              Beams!DC8
//
// and the torsional shear stress of the thin-walled tube,
//
//   q_tu = T x 1e6 / (2 x 0.85 x A_oh x t_e)         20 kN.m gives 2.071349251
//
// The 0.85 is the engine's (and the sheet's) factor on A_oh, not a number this
// test chose. The whole point of pinning it here is that a change to it moves
// every beam's stirrups.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/torsion/torsion_engine.dart';

/// Pins one number and, when it moves, prints where it came from, what it was,
/// what the engine now returns and by how much.
void _pin(
  String what,
  String source,
  double expected,
  double actual, {
  double tolerance = 1e-6,
}) {
  final delta = actual - expected;
  final pct = expected == 0 ? double.infinity : delta / expected * 100;
  expect(
    actual,
    closeTo(expected, tolerance),
    reason:
        '$what\n'
        '  source    : $source\n'
        '  old value : $expected\n'
        '  new value : $actual\n'
        '  difference: $delta (${pct.toStringAsFixed(3)}%)',
  );
}

TorsionInputs _beam({double torsion = 20, double shear = 1.0}) => TorsionInputs(
  widthMm: 250,
  depthMm: 500,
  effectiveDepthMm: 440,
  coverMm: 25,
  stirrupMm: 8,
  fcu: 30,
  fy: 400,
  fys: 240,
  torsionKNm: torsion,
  shearStressMpa: shear,
  shearConcreteMpa: 0.715542,
  type: TorsionType.equilibrium,
);

/// One printed quantity by the name the engine gives it.
TorsionQuantity _q(TorsionDesign d, String name) =>
    d.quantities.firstWhere((q) => q.name == name);

void main() {
  test('the stirrup centreline and the tube are the sheet\'s cells', () {
    final d = designTorsion(_beam());
    _pin(
      'x1',
      'Beams!DA8: b - 2(cover + phi_st/2) = 250 - 58',
      192,
      _q(d, 'x1').value,
      tolerance: 1e-9,
    );
    _pin(
      'y1',
      'Beams!DA8: h - 2(cover + phi_st/2) = 500 - 58',
      442,
      _q(d, 'y1').value,
      tolerance: 1e-9,
    );
    _pin(
      'A_oh',
      'Beams!DA8: 192 x 442',
      84864,
      _q(d, 'A_oh').value,
      tolerance: 1e-9,
    );
    _pin(
      'p_h',
      'Beams!DB8: 2 (192 + 442)',
      1268,
      _q(d, 'p_h').value,
      tolerance: 1e-9,
    );
    _pin(
      't_e',
      'Beams!DC8: A_oh / p_h',
      66.92744479495268,
      _q(d, 't_e').value,
      tolerance: 1e-9,
    );
    // The source travels with the number: a quantity that prints without its
    // cell is the thing the user asked not to have.
    expect(_q(d, 'A_oh').source.reference, contains('DA8'));
  });

  test('the torsional shear stress is the tube formula, with the 0.85 in it', () {
    final d = designTorsion(_beam(torsion: 20));
    _pin(
      'q_tu at 20 kN.m',
      'T x 1e6 / (2 x 0.85 x A_oh x t_e)',
      2.071349251465975,
      _q(d, 'q_tu').value,
      tolerance: 1e-9,
    );
    // Twice the torsion is twice the stress: the relation is linear and the
    // test says so, because a square-root or a squared term would pass a
    // single point.
    final twice = designTorsion(_beam(torsion: 40));
    _pin(
      'q_tu at 40 kN.m',
      'the same formula at twice the torque',
      2 * 2.071349251465975,
      _q(twice, 'q_tu').value,
      tolerance: 1e-9,
    );
  });

  test('a hollow section takes the smaller wall, never the bigger', () {
    final solid = designTorsion(_beam());
    final hollow = designTorsion(
      TorsionInputs(
        widthMm: 250,
        depthMm: 500,
        effectiveDepthMm: 440,
        coverMm: 25,
        stirrupMm: 8,
        fcu: 30,
        fy: 400,
        fys: 240,
        torsionKNm: 20,
        shearStressMpa: 1.0,
        shearConcreteMpa: 0.715542,
        type: TorsionType.equilibrium,
        hollowWallThicknessMm: 50,
      ),
    );
    _pin(
      't_e for a 50 mm wall',
      'min(A_oh / p_h, the wall entered) = min(66.927445, 50)',
      50,
      _q(hollow, 't_e').value,
      tolerance: 1e-9,
    );
    expect(
      _q(hollow, 'q_tu').value,
      greaterThan(_q(solid, 'q_tu').value),
      reason:
          'a thinner wall carries the same torque at a higher stress: 50 mm '
          'against 66.93 mm',
    );
  });

  test('no torsion type is a refusal, not a default', () {
    final d = designTorsion(
      TorsionInputs(
        widthMm: 250,
        depthMm: 500,
        effectiveDepthMm: 440,
        coverMm: 25,
        stirrupMm: 8,
        fcu: 30,
        fy: 400,
        fys: 240,
        torsionKNm: 20,
        shearStressMpa: 1.0,
        shearConcreteMpa: 0.715542,
      ),
    );
    expect(
      d.refused,
      isTrue,
      reason: 'equilibrium and compatibility are different designs, and the '
          'caller has to name one',
    );
    expect(d.steel, isNull);
  });

  test('the tension development length is Table 4-9 in bar diameters', () {
    // Table 4-9, p.4-53, the column headed f_y >= 500: 50 at f_cu 30 for a
    // 16 mm bar gives 800 mm. The workbook's ld_tens lookup is the same table.
    _pin(
      'L_d for f_cu 30, f_y 400, phi 16',
      'Table 4-9 p.4-53: 50 phi',
      800,
      tensionDevelopmentLength(fcu: 30, fy: 400, barMm: 16),
      tolerance: 1e-9,
    );
    _pin(
      'L_d for f_cu 20, f_y 400, phi 16',
      'Table 4-9 p.4-53: 60 phi at the first tabulated strength',
      960,
      tensionDevelopmentLength(fcu: 20, fy: 400, barMm: 16),
      tolerance: 1e-9,
    );
    _pin(
      'L_d for a mild bar, f_cu 30, phi 16',
      'Table 4-9 p.4-53, the f_y <= 280 column: 35 phi',
      560,
      tensionDevelopmentLength(fcu: 30, fy: 240, barMm: 16),
      tolerance: 1e-9,
    );
    // Below the lowest tabulated strength the lookup floors at 20 and does not
    // extrapolate a longer bar out of a table that stops.
    _pin(
      'L_d for f_cu 15',
      'the table stops at 20, and the floor is the table\'s first row',
      960,
      tensionDevelopmentLength(fcu: 15, fy: 400, barMm: 16),
      tolerance: 1e-9,
    );
  });
}
