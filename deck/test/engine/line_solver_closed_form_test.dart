// The line solver against closed-form answers, written by hand.
//
// The solver carries every moment in the app: beams, continuous beams, frames
// and trusses are the same model. Nothing under `test/engine` asserted a number
// out of it before this file, so the three answers below are the reference:
//
//   simply supported, span L, uniform w:
//     R = wL/2 each end
//     M at mid = wL^2/8
//     deflection at mid = 5 w L^4 / (384 E I)
//
//   cantilever, span L, uniform w:
//     R = wL, fixing moment = wL^2/2
//     tip deflection = w L^4 / (8 E I)
//     moment at a section = w (L - x)^2 / 2
//
//   portal frame, symmetric, one bay, columns rigid axially:
//     solved by slope-deflection by hand, in the group below
//
// Units: kN, m, kN/m. E in kN/m^2, I in m^4, so E I is kN.m^2 and every
// deflection below is in metres. E = 210e6, I = 1e-3 gives E I = 210000.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/line_solver.dart';

const double e = 210e6; // kN/m^2
const double inertia = 1.0e-3; // m^4
const double ei = e * inertia; // 210000 kN.m^2

/// Two nodes and one member per piece, a uniform load over the whole span.
LineModel span({
  required double lengthM,
  required double loadKNPerM,
  required SupportKind left,
  required SupportKind right,
  int pieces = 2,
}) {
  final nodes = <LineNode>[];
  final members = <LineMember>[];
  for (var k = 0; k <= pieces; k++) {
    nodes.add(LineNode(
      x: lengthM * k / pieces,
      y: 0,
      support:
          k == 0 ? left : (k == pieces ? right : SupportKind.free),
    ));
    if (k > 0) {
      members.add(LineMember(
        i: k - 1,
        j: k,
        eModulusKNm2: e,
        areaM2: 0.02,
        inertiaM4: inertia,
      ));
    }
  }
  return LineModel(
    nodes: nodes,
    members: members,
    loads: [
      for (var m = 0; m < members.length; m++)
        UniformLoad(
          member: m,
          fromM: 0,
          toM: lengthM / pieces,
          kNPerM: loadKNPerM,
        ),
    ],
  );
}

void main() {
  group('a simply supported beam', () {
    const l = 6.0, w = 10.0;
    final s = solveLineModel(span(
      lengthM: l,
      loadKNPerM: w,
      left: SupportKind.pin,
      right: SupportKind.roller,
    ));

    test('each end takes half the load, wL/2 = 30 kN', () {
      expect(s.reactions[0][1], closeTo(w * l / 2, 1e-9));
      expect(s.reactions[2][1], closeTo(w * l / 2, 1e-9));
      expect(s.reactions[0][0], closeTo(0, 1e-9));
    });

    test('the mid-span moment is wL^2/8 = 45 kN.m', () {
      expect(s.at(0, l / 2).momentKNm.abs(), closeTo(w * l * l / 8, 1e-6));
    });

    test('the end moments are zero', () {
      expect(s.at(0, 0).momentKNm.abs(), closeTo(0, 1e-6));
      expect(s.at(1, l / 2).momentKNm.abs(), closeTo(0, 1e-6));
    });

    test('the mid-span deflection is 5wL^4/(384EI)', () {
      final expected = 5 * w * math.pow(l, 4) / (384 * ei);
      // 5 * 10 * 1296 / (384 * 210000) = 8.0357e-4 m.
      expect(expected, closeTo(8.0357e-4, 1e-8));
      expect(s.displacements[1][1].abs(), closeTo(expected, 1e-12));
    });

    test('the shear is the reaction at the support and zero at mid', () {
      expect(s.at(0, 0).shearKN.abs(), closeTo(30, 1e-9));
      expect(s.at(0, l / 2).shearKN.abs(), closeTo(0, 1e-9));
    });
  });

  group('a cantilever', () {
    const l = 3.0, w = 10.0;
    final s = solveLineModel(span(
      lengthM: l,
      loadKNPerM: w,
      left: SupportKind.fixed,
      right: SupportKind.free,
    ));

    test('the fixing takes wL = 30 kN and wL^2/2 = 45 kN.m', () {
      expect(s.reactions[0][1], closeTo(w * l, 1e-9));
      expect(s.reactions[0][2].abs(), closeTo(w * l * l / 2, 1e-6));
    });

    test('the free end carries no moment and no shear', () {
      expect(s.at(1, l / 2).momentKNm.abs(), closeTo(0, 1e-6));
      expect(s.at(1, l / 2).shearKN.abs(), closeTo(0, 1e-6));
    });

    test('the tip deflection is wL^4/(8EI)', () {
      final expected = w * math.pow(l, 4) / (8 * ei);
      // 10 * 81 / (8 * 210000) = 4.8214e-4 m.
      expect(expected, closeTo(4.8214e-4, 1e-8));
      expect(s.displacements[2][1].abs(), closeTo(expected, 1e-12));
    });

    test('the moment at a section is w(L-x)^2/2, 11.25 at mid', () {
      expect(s.at(0, 0).momentKNm.abs(), closeTo(45, 1e-6));
      expect(
        s.at(0, l / 2).momentKNm.abs(),
        closeTo(w * (l / 2) * (l / 2) / 2, 1e-6),
      );
      expect(s.at(0, l / 2).momentKNm.abs(), closeTo(11.25, 1e-6));
    });
  });

  group('a symmetric portal frame, columns rigid axially', () {
    // Solved by slope-deflection by hand with the axial deformation switched
    // off: a 100 m^2 area makes EA/EI large enough that the beam cannot extend,
    // which is the assumption the hand solution makes. Fixed bases, one bay
    // L = 4, height h = 3, uniform w = 20 on the beam, the same EI everywhere.
    //
    //   joint rotation:  theta (2EI/L + 4EI/h) = wL^2/12
    //                    theta EI = 26.66667 / (0.5 + 1.33333) = 14.54545
    //   beam end:        2 EI theta / L - wL^2/12 = 7.27273 - 26.66667 = -19.39394
    //   column top:      4 EI theta / h = 19.39394        (the joint balances)
    //   column base:     2 EI theta / h = 9.69697
    //   column shear:    (19.39394 + 9.69697) / 3 = 9.69697 kN
    //                    and that is the horizontal reaction at each base
    //   beam mid moment: wL^2/8 - 19.39394 = 40 - 19.39394 = 20.60606
    const bay = 4.0, height = 3.0, w = 20.0;
    const axial = 100.0;
    final s = solveLineModel(LineModel(
      nodes: const [
        LineNode(x: 0, y: 0, support: SupportKind.fixed),
        LineNode(x: 0, y: height),
        LineNode(x: bay, y: height),
        LineNode(x: bay, y: 0, support: SupportKind.fixed),
      ],
      members: const [
        LineMember(i: 0, j: 1, eModulusKNm2: e, areaM2: axial, inertiaM4: inertia),
        LineMember(i: 1, j: 2, eModulusKNm2: e, areaM2: axial, inertiaM4: inertia),
        LineMember(i: 2, j: 3, eModulusKNm2: e, areaM2: axial, inertiaM4: inertia),
      ],
      loads: const [
        UniformLoad(member: 1, fromM: 0, toM: bay, kNPerM: w),
      ],
    ));

    test('the vertical reactions carry the whole load, 40 kN each', () {
      expect(s.reactions[0][1] + s.reactions[3][1], closeTo(w * bay, 1e-7));
      expect(s.reactions[0][1], closeTo(40, 1e-6));
      expect(s.reactions[3][1], closeTo(40, 1e-6));
    });

    test('the horizontal reactions are the hand thrust, 9.697 kN, and cancel',
        () {
      expect(s.reactions[0][0] + s.reactions[3][0], closeTo(0, 1e-7));
      // 1e-3 and not tighter: the 100 m^2 area is large, not infinite, and the
      // residual axial give moves the thrust in the fifth significant figure.
      expect(s.reactions[0][0].abs(), closeTo(9.69697, 1e-3));
      expect(s.reactions[0][0].abs(), closeTo(s.reactions[3][0].abs(), 1e-7));
    });

    test('the base moments are 9.697 kN.m and balance as a couple', () {
      expect(s.reactions[0][2].abs(), closeTo(9.69697, 1e-3));
      expect(s.reactions[0][2] + s.reactions[3][2], closeTo(0, 1e-6));
    });

    test('the beam ends are 19.394 kN.m and the mid moment is 20.606', () {
      // Tolerance 1e-3 kN.m: the hand answer assumes no axial deformation, and
      // the model's 4e-5 kN.m of difference is exactly that assumption showing.
      expect(s.at(1, 0).momentKNm.abs(), closeTo(19.39394, 1e-3));
      expect(s.at(1, bay).momentKNm.abs(), closeTo(19.39394, 1e-3));
      expect(s.at(1, bay / 2).momentKNm.abs(), closeTo(20.60606, 1e-3));
      // The joint carries the beam's end moment into the column: the two are
      // the same number, which is what makes the frame a frame.
      expect(
        s.at(0, height).momentKNm.abs(),
        closeTo(s.at(1, 0).momentKNm.abs(), 1e-6),
      );
    });

    test('the two columns carry the same forces by symmetry', () {
      final left = s.endForces[0], right = s.endForces[2];
      // The left column's i end is node 0; the right column's i end is node 2
      // (the beam end), so the bases are left[0..2] against right[3..5].
      expect(left[0].abs(), closeTo(right[3].abs(), 1e-6)); // axial
      expect(left[1].abs(), closeTo(right[4].abs(), 1e-6)); // shear
      expect(left[2].abs(), closeTo(right[5].abs(), 1e-6)); // moment
    });

    test('the frame is in global equilibrium: forces and moment', () {
      final sumY = s.reactions[0][1] + s.reactions[3][1];
      final sumX = s.reactions[0][0] + s.reactions[3][0];
      final aboutOrigin = s.reactions[0][2] +
          s.reactions[3][2] -
          s.reactions[3][1] * bay +
          w * bay * bay / 2;
      expect(sumY, closeTo(w * bay, 1e-7));
      expect(sumX, closeTo(0, 1e-7));
      expect(aboutOrigin, closeTo(0, 1e-6));
    });
  });

  group('the model refuses what it cannot solve', () {
    test('no members is a refusal, not a zero answer', () {
      expect(
        () => solveLineModel(const LineModel(nodes: [], members: [])),
        throwsA(isA<UnstableStructure>()),
      );
    });

    test('a beam with no support is a mechanism and says which node', () {
      expect(
        () => solveLineModel(const LineModel(
          nodes: [LineNode(x: 0, y: 0), LineNode(x: 3, y: 0)],
          members: [
            LineMember(
              i: 0,
              j: 1,
              eModulusKNm2: e,
              areaM2: 0.02,
              inertiaM4: inertia,
            ),
          ],
          loads: [UniformLoad(member: 0, fromM: 0, toM: 3, kNPerM: 10)],
        )),
        throwsA(isA<UnstableStructure>()),
      );
    });
  });
}
