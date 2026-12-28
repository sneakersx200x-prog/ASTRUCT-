// The canopy case of 7-6-9, against arithmetic done by hand.
//
// The canopy is the special case whose load is a force normal to the surface:
// C_f k q A acts square to the slope, and the design needs it as a vertical and
// a horizontal component. So the two things to hold are the coefficient by
// slope and the resolution, and the second is a trigonometry identity that has
// to hold whatever the coefficient and k are.
//
//   table (7-9), p.7-101:  C_f 0.90 up to 10 degrees, 1.10 at 20, 1.30 at 30
//                          a/d 0.35 up to 10, 0.45 at 20, 0.50 at 30
//                          printed with both signs; the design takes the worse
//   F = C_f k q A,  vertical = F cos(slope),  horizontal = F sin(slope)
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_special.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';

WindCaseResult _canopy({
  double? slope = 20,
  double? width = 6,
  double? depth = 3,
  WindCanopyPosition? position = WindCanopyPosition.aboveBuilding,
  double height = 10,
  double q = 0.6,
}) => canopyDesign(
  qKnm2: q,
  exposure: WindExposure.b,
  heightM: height,
  i: WindCanopyInputs(
    slopeDeg: slope,
    widthM: width,
    depthM: depth,
    position: position,
  ),
);

/// The number on a line, as the card prints it.
double _line(WindCaseResult r, String label, {int which = 0}) {
  final l = r.lines.firstWhere((e) => e.label.startsWith(label));
  final nums = RegExp(r'-?\d+\.?\d*').allMatches(l.value).toList();
  return double.parse(nums[which][0]!);
}

void main() {
  group('the coefficient is read by slope', () {
    test('up to 10 degrees it is 0.90 and a/d is 0.35, flat', () {
      expect(_canopy(slope: 5).cf!.low, 0.90);
      expect(_canopy(slope: 10).cf!.low, 0.90);
      expect(_line(_canopy(slope: 5), 'a/d'), 0.35);
    });

    test('20 degrees reads 1.10 and 30 reads 1.30', () {
      expect(_canopy(slope: 20).cf!.low, 1.10);
      expect(_canopy(slope: 30).cf!.low, 1.30);
      expect(_line(_canopy(slope: 30), 'a/d'), 0.50);
    });

    test('between the printed rows it interpolates', () {
      // half way from 1.10 at 20 to 1.30 at 30
      expect(_canopy(slope: 25).cf!.low, closeTo(1.20, 1e-12));
      // half way from 0.45 to 0.50
      expect(_line(_canopy(slope: 25), 'a/d'), 0.47);
    });

    test('above 30 degrees the table stops and the case is refused', () {
      final r = _canopy(slope: 35);
      expect(r.forceKn, isNull);
      expect(r.refusals.map((e) => e.code), contains('CANOPY_SLOPE_ABOVE_TABLE'));
    });
  });

  group('the force is C_f k q A, normal to the surface', () {
    test('the area is the width times the depth', () {
      expect(_canopy(width: 6, depth: 3).areaM2, 18);
      expect(_line(_canopy(width: 6, depth: 3), 'A'), 18.0);
    });

    test('the same slope and height share k, so doubling the area doubles F',
        () {
      final one = _canopy(width: 6, depth: 3);
      final two = _canopy(width: 12, depth: 3);
      expect(two.forceKn! / one.forceKn!, closeTo(2, 1e-12));
    });

    test('the normal force is C_f x k x q x A, and the card prints it', () {
      // 1.10 * k * 0.6 * 18 with k the same for both: the printed force and
      // the printed area have to be consistent with the printed coefficient.
      final r = _canopy(slope: 20, width: 6, depth: 3);
      final printed = _line(r, 'F normal');
      expect(printed, closeTo(r.forceKn!, 0.05));
      final k = r.forceKn! / (r.cf!.low * 0.6 * 18);
      expect(k, greaterThan(0));
      // k at 10 m in exposure B is between 0 and 2, and the ratio above is what
      // the coefficient is multiplied by.
      expect(k, lessThan(2));
    });
  });

  group('the resolution into components is the trigonometry', () {
    test('vertical is F cos(slope) and horizontal is F sin(slope)', () {
      for (final slope in [0.0, 10.0, 20.0, 30.0]) {
        final r = _canopy(slope: slope);
        final f = r.forceKn!;
        final v = _line(r, 'components', which: 0);
        final h = _line(r, 'components', which: 1);
        final rad = slope * math.pi / 180;
        expect(v, closeTo(f * math.cos(rad), 0.1), reason: 'slope $slope');
        expect(h, closeTo(f * math.sin(rad), 0.1), reason: 'slope $slope');
      }
    });

    test('the two components rebuild the force: V^2 + H^2 = F^2', () {
      final r = _canopy(slope: 30);
      final f = r.forceKn!;
      final v = _line(r, 'components', which: 0);
      final h = _line(r, 'components', which: 1);
      expect(math.sqrt(v * v + h * h), closeTo(f, 0.1));
      // At 30 degrees the vertical is 0.866 F and the horizontal is 0.5 F.
      expect(v / f, closeTo(0.866, 0.005));
      expect(h / f, closeTo(0.5, 0.005));
    });

    test('a flat canopy has no horizontal component at all', () {
      final r = _canopy(slope: 0);
      expect(_line(r, 'components', which: 1), closeTo(0, 1e-9));
      expect(_line(r, 'components', which: 0), closeTo(r.forceKn!, 0.05));
    });
  });

  group('a missing input is a refusal that names itself', () {
    test('the position has no default: the table prints no rule for it', () {
      final r = _canopy(position: null);
      expect(r.forceKn, isNull);
      expect(r.refusals.map((e) => e.code), contains('CANOPY_POSITION_NOT_SET'));
    });

    test('the slope, width and depth are refused together', () {
      final r = _canopy(depth: null);
      expect(r.refusals.map((e) => e.code),
          contains('CANOPY_DIMENSIONS_NOT_SET'));
    });
  });
}
