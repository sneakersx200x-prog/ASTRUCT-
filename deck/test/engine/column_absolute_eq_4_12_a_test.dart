// One absolute number for the column engine, computed by hand from the clause.
//
// A relation catches an internal error. If both sides move together - a unit
// conversion, an extra factor, a wrong scale - the relation stays green and the
// tree says everything is fine on numbers that are wrong. The columns gained
// 42.4 % of their steel and no test noticed, because every test there compares
// the engine with the engine.
//
// The number below was computed by hand, not read off the engine:
//
//   ECP 203, cl 4-2-1-3, p.4-11, Eq [4-12-a], tied columns:
//       P_u = 0.35 f_cu (A_c - A_s) + 0.67 f_y A_s
//   Section 400 x 400 mm, f_cu = 30 N/mm2, f_y = 400 N/mm2, 8 Ø16
//       A_s = 8 * pi * 16^2 / 4                  = 1608.50 mm2
//       A_c = 400 * 400                          = 160000 mm2
//       0.35 * 30 * (160000 - 1608.50)           = 1663111 N = 1663.11 kN
//       0.67 * 400 * 1608.50                     =  430944 N =  431.08 kN
//       P_u                                      = 2094.19 kN
//
// The coefficients themselves are locked by the second test against what the
// code prints on the same page: Eq [4-12-c] prints 1.14 x (0.35, 0.67) =
// (0.40, 0.76), so a test that only compared the engine's own coefficients with
// themselves would miss a wrong coefficient that both sides share.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';

/// The section the hand calculation is written for.
const double _bMm = 400;
const double _hMm = 400;
const double _fcu = 30;
const double _fy = 400;
const double _barMm = 16;
const int _bars = 8;

/// The steel ratio of that section, which is the `rho` the engine's form of
/// Eq [4-12-a] carries.
double get _rho =>
    _bars * 3.141592653589793 * _barMm * _barMm / 4 / (_bMm * _hMm);

/// Computed by hand above, from Eq [4-12-a] p.4-11. Not a reading of the engine.
const double _handPuKn = 2094.19;

void main() {
  test('the axial capacity is the number computed by hand, Eq [4-12-a] p.4-11',
      () {
    final ColumnsConfig c = ColumnsConfig(
      fcu: _fcu,
      fy: _fy,
      coverMm: 25,
      rhoTrial: _rho,
    );
    // The engine writes Eq [4-12-a] per mm2 of section: P_u / A_c.
    final double enginePuKn = c.sizingDenominator * (_bMm * _hMm) / 1000.0;
    final double diffKn = enginePuKn - _handPuKn;
    expect(
      diffKn.abs(),
      lessThan(0.02),
      reason: 'Eq [4-12-a] p.4-11, 400x400, 8Ø16, f_cu 30, f_y 400\n'
          '  engine   = ${enginePuKn.toStringAsFixed(2)} kN\n'
          '  by hand  = ${_handPuKn.toStringAsFixed(2)} kN\n'
          '  diff     = ${diffKn.toStringAsFixed(2)} kN\n'
          '  rho      = ${_rho.toStringAsFixed(6)}',
    );
  });

  // Eq [4-12-c] on the same page prints 1.14 x (0.35, 0.67) = (0.40, 0.76) for
  // the spiral column. The pair is what the code prints, so the coefficients are
  // locked against the page and not against themselves.
  //
  // The page prints two decimals, and 1.14 x 0.35 is 0.3990, not 0.4000: the
  // print is rounded, so the tolerance is half of the last printed digit. That
  // is the limit of this lock - it holds 0.35 against 0.30, and it cannot tell
  // 0.35 from 0.351.
  test('the two coefficients are the ones Eq [4-12-c] p.4-11 prints', () {
    final ColumnsConfig c = ColumnsConfig(fcu: _fcu, fy: _fy, coverMm: 25);
    const double spiral = 1.14;
    const double printedSpiralA = 0.40;
    const double printedSpiralB = 0.76;
    expect(
      (spiral * c.k1 - printedSpiralA).abs(),
      lessThanOrEqualTo(0.005),
      reason: '1.14 x k1 = ${(spiral * c.k1).toStringAsFixed(4)}, '
          'the page prints $printedSpiralA',
    );
    expect(
      (spiral * c.k2 - printedSpiralB).abs(),
      lessThanOrEqualTo(0.005),
      reason: '1.14 x k2 = ${(spiral * c.k2).toStringAsFixed(4)}, '
          'the page prints $printedSpiralB',
    );
  });
}
