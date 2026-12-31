// The beam solver against closed-form answers, by hand.
//
// beam_solver (572 lines) had no numeric test and no screen. It is reached now
// by influence_line.dart and, through it, by the internal-force screen; the
// other file that imported it, load_cases.dart, was deleted on 31 December as a
// strictly weaker second beam envelope. Method: direct stiffness on Euler-Bernoulli elements
// with EI taken as 1, then Q and M read by statics from the left free body.
//
//   simply supported, span L, uniform w:  R = wL/2,  M(mid) = wL^2/8
//   simply supported, span L, point P at mid:  R = P/2,  M(mid) = PL/4
//   cantilever, span L, uniform w:  R = wL,  M(fix) = wL^2/2
//   two equal spans L, uniform w on both (three-moment):
//     R_end = 0.375 wL, R_middle = 1.25 wL, M over the middle support = -wL^2/8
//
// EI = 1 in this module, so a deflection is 5wL^4/384 in m for the numbers
// below and not a millimetre figure.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/beam_model.dart';
import 'package:astruct/engine/design/frame/beam_solver.dart';

void main() {
  group('a simply supported beam, 6 m, uniform 10 kN/m', () {
    final s = solveBeam(BeamModel(
      spans: const [6.0],
      supports: const [SupportKind.pin, SupportKind.roller],
      loads: const [BeamLoad.uniform(0, 6, 10)],
    ));

    test('the beam is stable and each end takes wL/2 = 30 kN', () {
      expect(s.stable, isTrue);
      expect(s.reactions[0], closeTo(30, 1e-9));
      expect(s.reactions[1], closeTo(30, 1e-9));
    });

    test('the mid-span moment is wL^2/8 = 45 kNm and the ends are zero', () {
      expect(s.momentAt(3).abs(), closeTo(45, 1e-9));
      expect(s.momentAt(0).abs(), closeTo(0, 1e-9));
      expect(s.momentAt(6).abs(), closeTo(0, 1e-9));
    });

    test('the shear is the reaction just inside the support and zero at mid',
        () {
      // Read at 0 + eps, not at 0: the section at exactly 0 has an empty free
      // body to its left, so the support's own reaction is not in it and the
      // value there is 0 by the module's convention, not 30.
      expect(s.shearAt(0).abs(), closeTo(0, 1e-9));
      expect(s.shearAt(0.0001).abs(), closeTo(30, 1e-2));
      expect(s.shearAt(3).abs(), closeTo(0, 1e-9));
      expect(s.shearAt(5.9999).abs(), closeTo(30, 1e-2));
    });

    test('the mid-span deflection is 5wL^4/(384 EI), 168.75 with EI = 1', () {
      // The solution carries one deflection per node, and a node exists only at
      // a span end, a support or a load point - so a mid-span value needs an
      // extra node there.
      expect(s.deflections.length, 2);
      expect(s.deflections[0], closeTo(0, 1e-12));
      expect(s.deflections[1], closeTo(0, 1e-12));

      final withMid = solveBeam(
        BeamModel(
          spans: const [6.0],
          supports: const [SupportKind.pin, SupportKind.roller],
          loads: const [BeamLoad.uniform(0, 6, 10)],
        ),
        extraNodes: const [3.0],
      );
      // 5 * 10 * 1296 / 384 = 168.75
      expect(withMid.deflections[1].abs(), closeTo(168.75, 1e-6));
    });
  });

  group('a point load at mid-span', () {
    final s = solveBeam(BeamModel(
      spans: const [6.0],
      supports: const [SupportKind.pin, SupportKind.roller],
      loads: const [BeamLoad.point(3, 40)],
    ));

    test('each end takes P/2 = 20 kN', () {
      expect(s.reactions[0], closeTo(20, 1e-9));
      expect(s.reactions[1], closeTo(20, 1e-9));
    });

    test('the moment under the load is PL/4 = 60 kNm', () {
      expect(s.momentAt(3).abs(), closeTo(60, 1e-9));
    });

    test('the shear steps by the load across the point', () {
      final left = s.shearAt(3 - 1e-6).abs();
      final right = s.shearAt(3 + 1e-6).abs();
      expect(left, closeTo(20, 1e-4));
      expect(right, closeTo(20, 1e-4));
      // Opposite signs: the shear changes side at the load.
      expect(s.shearAt(3 - 1e-6) * s.shearAt(3 + 1e-6), lessThan(0));
    });
  });

  group('a cantilever, 3 m, uniform 10 kN/m', () {
    final s = solveBeam(BeamModel(
      spans: const [3.0],
      supports: const [SupportKind.fixed, null],
      loads: const [BeamLoad.uniform(0, 3, 10)],
    ));

    test('the fixing takes wL = 30 kN and wL^2/2 = 45 kNm', () {
      expect(s.reactions[0], closeTo(30, 1e-9));
      expect(s.reactionMoments[0].abs(), closeTo(45, 1e-9));
    });

    test('the free end carries nothing', () {
      expect(s.momentAt(3).abs(), closeTo(0, 1e-9));
      expect(s.shearAt(3).abs(), closeTo(0, 1e-9));
    });

    test('the tip deflection is wL^4/(8 EI), 101.25 with EI = 1', () {
      // 10 * 81 / 8 = 101.25
      expect(s.deflections.last.abs(), closeTo(101.25, 1e-6));
    });
  });

  group('a continuous beam, two equal spans of 4 m, uniform 10', () {
    // Three-moment on two equal spans: R ends 0.375 wL = 15 each, R middle
    // 1.25 wL = 50, and the hogging over the middle support wL^2/8 = 20.
    final s = solveBeam(BeamModel(
      spans: const [4.0, 4.0],
      supports: const [
        SupportKind.pin,
        SupportKind.roller,
        SupportKind.roller,
      ],
      loads: const [BeamLoad.uniform(0, 8, 10)],
    ));

    test('the reactions are 15, 50 and 15 kN', () {
      expect(s.reactions[0], closeTo(15, 1e-6));
      expect(s.reactions[1], closeTo(50, 1e-6));
      expect(s.reactions[2], closeTo(15, 1e-6));
    });

    test('the reactions carry the whole load, 80 kN', () {
      final sum = s.reactions.fold<double>(0, (a, r) => a + r);
      expect(sum, closeTo(80, 1e-6));
    });

    test('the hogging over the middle support is wL^2/8 = 20 kNm', () {
      expect(s.momentAt(4).abs(), closeTo(20, 1e-6));
    });

    test('the sagging at the middle of each span is below the hogging', () {
      // For two equal spans the maximum sagging is 0.0703 wL^2 = 11.25 kNm
      // at about 0.375 L from the end.
      final sag = s.momentAt(1.5).abs();
      expect(sag, closeTo(0.0703 * 10 * 16, 0.05));
      expect(sag, lessThan(s.momentAt(4).abs()));
    });
  });

  group('a beam with no support is refused, not answered', () {
    test('an unsupported beam does not come back stable', () {
      final s = solveBeam(BeamModel(
        spans: const [4.0],
        supports: const [null, null],
        loads: const [BeamLoad.uniform(0, 4, 10)],
      ));
      expect(s.stable, isFalse);
      // The refusal is the dictionary's key now, not the sentence: the engine
      // returns the key and the page prints the words.
      expect(s.errorKey, isNotNull);
    });
  });
}
