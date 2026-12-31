// The reference building's wind force, from the two numbers the screen prints.
//
// The wind page shows V = 33 m/s and a total force of 164.6 kN on 186.0 m2.
// A number on a screen with no test behind it is a number nobody knows, so the
// arithmetic is here, and every step of it is a printed table:
//
//   q   = 0.5 x rho x V^2 x C_t x C_s / 1000        Eq (7-4) p.7-85
//       = 0.5 x 1.25 x 33^2 x 1.00 x 1.00 / 1000
//       = 0.680625 kN/m2                             the page prints 0.68
//   net = C_p windward - C_p leeward                 the two external faces
//       = 0.80 - (-0.50) = 1.30                      figure (7-6) p.7-88
//   area= the face the wind strikes, 15.0 m x the 12.4 m it acts over - the
//         page prints the area it used: 186.0 m2
//   F   = q x net x k x area                        k = 1.00, table (7-3) C
//       = 0.680625 x 1.30 x 1.00 x 186.0 = 164.58 kN
//
// The reference building states all of it: Cairo 33 m/s from table (7-1), flat
// ground k = 1.00 from table (7-2), exposure C from table (7-3), C_s = 1.00
// from annex 7-A, and 15 x 12 m of plan.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/results/wind_base.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';

void main() {
  test('the reference wind force is the arithmetic on the printed numbers', () {
    final Project p = referenceProject();
    final WindRun run = windRunOf(p);
    expect(run.hasNumbers, isTrue, reason: 'the wind run did not produce');
    final double q = run.qKnm2!;
    final double area = run.exposedAreaM2!;
    final double total = run.totalForceKn!;

    // Step one: q from V. 0.5 x 1.25 x 33^2 / 1000, C_t and C_s both 1.00.
    expect(q, closeTo(0.680625, 1e-6));

    // Step two: the force is q x the net of the two external faces x k x area.
    // The net is 1.30 - windward 0.80 less leeward -0.50, figure (7-6) - and k
    // is 1.00 for flat ground in exposure C.
    const double net = 0.80 - (-0.50);
    const double k = 1.00;
    expect(total, closeTo(q * net * k * area, 1e-6),
        reason: 'the total is not the product of the numbers the page prints');
    expect(total, closeTo(164.58, 0.02));
    expect(area, closeTo(186.0, 0.1));
  });

  test('the same run read twice is the same number', () {
    // The page, the footings and the report all read this run; two reads of one
    // project must not be two buildings.
    final Project p = referenceProject();
    final double first = windRunOf(p).totalForceKn!;
    final double second = windRunOf(p).totalForceKn!;
    expect(second, first);
  });
}
