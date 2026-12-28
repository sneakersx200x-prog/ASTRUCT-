// The chimney of 7-6-6: the shape decides the load by a factor of 2.86.
//
// table (7-6), p.7-97, C_f against the three printed h/d columns 1, 7 and 25:
//
//   square, wind square to the face   1.30  1.40  2.00
//   square, wind along the diagonal   1.00  1.10  1.50
//   hexagonal or octagonal            1.00  1.20  1.40
//   circular, smooth (d'/d = 0.00)    0.50  0.60  0.70
//
// and a circular chimney reads a second set of rows by the roughness ratio the
// code prints as a number:
//
//   d'/d = 0.02   0.70  0.80  0.90
//   d'/d = 0.08   0.80  1.00  1.20
//
// Between the three h/d columns it interpolates and says so; above 25 the table
// prints nothing and the case stops.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_special.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';

WindCaseResult _chimney({
  WindChimneyShape? shape = WindChimneyShape.squarePerpendicular,
  double? diameter = 1.0,
  double? height = 10,
  WindChimneyState? state = WindChimneyState.working,
  double? protrusion,
  double q = 0.6,
  WindChimneyWind? wind = WindChimneyWind.perpendicularToFace,
}) => chimneyDesign(
  qKnm2: q,
  exposure: WindExposure.b,
  i: WindChimneyInputs(
    shape: shape,
    diameterM: diameter,
    heightM: height,
    state: state,
    protrusionDepthM: protrusion,
    wind: wind,
  ),
);

TableReading _cf(WindChimneyShape shape, double hd, [double roughness = 0]) =>
    chimneyCf(shape: shape, hd: hd, roughnessRatio: roughness)!;

void main() {
  group('the shape is the load, not a detail', () {
    test('at h/d = 25 a square face reads 2.00 and a smooth circular 0.70', () {
      expect(_cf(WindChimneyShape.squarePerpendicular, 25).low, 2.00);
      expect(_cf(WindChimneyShape.circular, 25).low, 0.70);
      expect(2.00 / 0.70, closeTo(2.857, 0.001));
    });

    test('wind along the diagonal is less than square to the face', () {
      expect(_cf(WindChimneyShape.squareDiagonal, 1).low, 1.00);
      expect(_cf(WindChimneyShape.squareDiagonal, 1).low,
          lessThan(_cf(WindChimneyShape.squarePerpendicular, 1).low));
      expect(_cf(WindChimneyShape.squareDiagonal, 25).low,
          lessThan(_cf(WindChimneyShape.squarePerpendicular, 25).low));
    });

    test('hexagonal is never above the square face, and crosses the diagonal',
        () {
      for (final hd in [1.0, 7.0, 25.0]) {
        final hex = _cf(WindChimneyShape.hexagonalOctagonal, hd).low;
        expect(hex,
            lessThanOrEqualTo(_cf(WindChimneyShape.squarePerpendicular, hd).low),
            reason: 'h/d $hd');
      }
      // At the bottom column it is the diagonal's 1.00; at the top it is 1.40,
      // UNDER the diagonal's 1.50. The two columns cross, which is why neither
      // is a scale factor on the other.
      expect(_cf(WindChimneyShape.hexagonalOctagonal, 1).low, 1.00);
      expect(_cf(WindChimneyShape.hexagonalOctagonal, 25).low, 1.40);
      expect(_cf(WindChimneyShape.squareDiagonal, 25).low, 1.50);
      expect(_cf(WindChimneyShape.hexagonalOctagonal, 25).low,
          lessThan(_cf(WindChimneyShape.squareDiagonal, 25).low));
    });
  });

  group('a circular chimney reads a second table by its roughness', () {
    test('the three printed ratios read their own rows at h/d = 25', () {
      expect(_cf(WindChimneyShape.circular, 25, 0.00).low, 0.70);
      expect(_cf(WindChimneyShape.circular, 25, 0.02).low, 0.90);
      expect(_cf(WindChimneyShape.circular, 25, 0.08).low, 1.20);
    });

    test('roughness only makes it worse, never better', () {
      var previous = 0.0;
      for (final r in [0.00, 0.02, 0.08]) {
        final v = _cf(WindChimneyShape.circular, 7, r).low;
        expect(v, greaterThan(previous), reason: 'roughness $r');
        previous = v;
      }
    });

    test('a roughness between the printed ones is read between them', () {
      expect(_cf(WindChimneyShape.circular, 1, 0.05).low, closeTo(0.75, 1e-12));
    });
  });

  group('between the h/d columns it interpolates, and above them it stops', () {
    test('h/d = 4 is half way from 1.30 to 1.40', () {
      expect(_cf(WindChimneyShape.squarePerpendicular, 4).low,
          closeTo(1.35, 1e-12));
    });

    test('h/d = 16 is half way from 1.40 to 2.00', () {
      expect(_cf(WindChimneyShape.squarePerpendicular, 16).low,
          closeTo(1.70, 1e-12));
    });

    test('above h/d = 25 the table prints nothing', () {
      expect(
          chimneyCf(
              shape: WindChimneyShape.circular, hd: 26, roughnessRatio: 0),
          isNull);
      final r = _chimney(height: 26, diameter: 1);
      expect(r.gates.map((g) => g.code), contains('CHIMNEY_HD_ABOVE_TABLE'));
      expect(r.refusals.map((e) => e.code), contains('CHIMNEY_HD_ABOVE_TABLE'));
    });

    test('a height of zero is refused before an h/d is formed', () {
      // The design refuses it at the input, before the gate is reached; the
      // gate's own reading of zero is held in wind_gates_closed_form_test.dart.
      final r = _chimney(height: 0);
      expect(r.cf, isNull);
      expect(r.refusals, isNotEmpty);
      expect(r.refusals.first.code, contains('CHIMNEY'));
    });
  });

  group('a missing input is a refusal that names itself', () {
    test('the shape has no default', () {
      final r = _chimney(shape: null);
      expect(r.refusals.map((e) => e.code), contains('CHIMNEY_SHAPE_NOT_SET'));
    });

    test('the state has no default: +0.10 against -0.80 is a sign flip', () {
      final r = _chimney(state: null);
      expect(r.refusals.map((e) => e.code), contains('CHIMNEY_STATE_NOT_SET'));
    });
  });
}
