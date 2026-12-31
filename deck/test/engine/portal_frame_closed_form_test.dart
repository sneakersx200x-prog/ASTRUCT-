// The portal frame against a hand solution, written out here.
//
// portal_frame_engine (1074 lines) solves its frame with the app's general
// stiffness solver, lib/frame_solver.dart. This file solves the same frame a
// second way - by hand, as two unknowns - and hard-codes the result. The two
// derivations share no code, so agreement is a cross-check and not a
// repetition.
//
// The frame: one bay L = 6 m, height h = 4 m, beam 250 x 600, column
// 300 x 500, and the load is the design load: 1.40 x 20 + 1.60 x 10 = 44 kN/m
// (cl 3-2-1-1, Eq [3-1]). The hand derivation below was made at w = 30, the
// service sum the frame used to be solved on, and every moment, shear and
// displacement in it is scaled by 44/30 = 1.4666... : a linear frame analysis
// is linear in w, so that is a weaker check than a fresh derivation and it is
// the one stated here. E = 4400
// sqrt(f_cu) N/mm2 with f_cu = 30, gross sections. Symmetric load, so the two
// joints rotate opposite ways (theta and -theta) and move apart by the same
// amount: the unknowns are theta at the left joint and delta, the half spread.
//
//   EI_b = 108449.066 kN.m2,  EI_c = 75311.852 kN.m2,  EA_b = 3614968.9 kN
//
// Fixed bases, clockwise-positive end moments, psi = -delta/h on the column:
//
//   joint:   wL^2/12 + (2EI_b/L) theta + (2EI_c/h)(2 theta + 3 delta/h) = 0
//   sway:    (2EI_c/h^2)(3 theta + 6 delta/h) + 2 delta EA_b/L          = 0
//
//   theta = -8.122210e-4 rad,  delta = 1.881586e-5 m
//   M_beam = wL^2/12 + (2EI_b/L) theta          = 88.936416 kN.m
//   M_col top = (2EI_c/h)(2 theta + 3 delta/h)  = 88.936416 kN.m  (the joint)
//   M_col base = (2EI_c/h)(theta + 3 delta/h)   = 44.078516 kN.m
//
// Pinned bases, the base moment eliminated (M_base = 0 gives
// M_top = (3EI_c/h)(theta + delta/h)):
//
//   theta = -9.733036e-4 rad,  delta = 1.137257e-5 m
//   M_beam = 80.395889 kN.m,  M_col top = 80.395889 kN.m
//
// The spread is not noise: it is the frame's own thrust, the beam pulling the
// joints in as it sags, and it is what makes the fixed-base column base moment
// 30.0535 rather than the 30.3193 a no-spread column would give.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/portal_frame_engine.dart';

void main() {
  final fixed = analysePortalFrame(
    PortalFrameInput(fcu: 30, fy: 420, base: PortalBase.fixed),
  );
  final pinned = analysePortalFrame(
    PortalFrameInput(fcu: 30, fy: 420, base: PortalBase.pinned),
  );

  group('the concrete modulus is 4400 sqrt(f_cu) N/mm2, in kN/m2', () {
    test('f_cu = 30 gives 24,099,792.53 kN/m2', () {
      // 4400 * sqrt(30) = 24,099.79 N/mm2 = 24,099,792.53 kN/m2
      expect(fixed.eModulusKNm2, closeTo(4400 * math.sqrt(30) * 1000, 1e-6));
      expect(fixed.eModulusKNm2, closeTo(24099792.53, 0.01));
    });
  });

  group('fixed bases, w = 44 kN/m on a 6 m bay', () {
    test('the load is carried: 180 kN in, 180 kN out, 90 kN a column', () {
      expect(fixed.totalLoadKN, closeTo(264, 1e-9));
      expect(fixed.totalReactionKN, closeTo(264, 1e-9));
      expect(fixed.equilibriumRatio, closeTo(1, 1e-12));
      expect(fixed.columnAxialKN, closeTo(132, 1e-9));
    });

    test('the beam hogs 88.936416 kN.m at the joint axis', () {
      expect(fixed.beamEndMomentKNm, closeTo(88.936416, 1e-6));
    });

    test('the column top carries the beam moment and the base half of it', () {
      // Joint equilibrium: the monolithic joint has no applied moment, so the
      // column's top end moment is the beam's end moment.
      expect(fixed.columnTopMomentKNm, closeTo(88.936416, 1e-6));
      // Base: 44.078516 and not 30.3193, because the column also rotates by the
      // chord psi = -delta/h as the bay widens.
      expect(fixed.columnBaseMomentKNm, closeTo(44.078516, 1e-6));
      expect(fixed.columnBaseMomentKNm, isNot(closeTo(88.936416 / 2, 1e-3)));
    });

    test('the mid-span is wL^2/8 less the hogging: 109.063584 kN.m', () {
      // 44 * 36 / 8 = 198; 135 - 88.936416 = 109.063584
      expect(fixed.beamMidspanMomentKNm, closeTo(109.063584, 1e-6));
    });

    test('the beam shear is wL/2 = 90 kN and 121.0 kN at the column face', () {
      expect(fixed.beamShearKN, closeTo(132, 1e-9));
      // 90 - 30 * 0.25 = 121.0, half the column's 500 mm depth in from the axis.
      expect(fixed.beamShearAtFaceKN, closeTo(121.0, 1e-9));
    });

    test('a symmetric frame under a symmetric load does not sway', () {
      expect(fixed.swayMm.abs(), lessThan(1e-9));
      // What it does do is widen: 2 delta = 0.055194 mm.
      expect(fixed.spreadMm, closeTo(0.055194, 1e-6));
    });
  });

  group('pinned bases, the same frame', () {
    test('the base moment is zero, not a small number', () {
      expect(pinned.columnBaseMomentKNm, 0.0);
    });

    test('the beam hogs 80.395889 kN.m and the column top carries it', () {
      expect(pinned.beamEndMomentKNm, closeTo(80.395889, 1e-6));
      expect(pinned.columnTopMomentKNm, closeTo(80.395889, 1e-6));
    });

    test('a pinned base bends the beam less and the span more', () {
      // 135 - 80.395889 = 117.604111
      expect(pinned.beamMidspanMomentKNm, closeTo(117.604111, 1e-6));
      expect(pinned.beamMidspanMomentKNm, greaterThan(fixed.beamMidspanMomentKNm));
    });

    test('the load path is unchanged: 180 kN in, 90 kN a column, no sway', () {
      expect(pinned.totalReactionKN, closeTo(264, 1e-9));
      expect(pinned.columnAxialKN, closeTo(132, 1e-9));
      expect(pinned.swayMm.abs(), lessThan(1e-9));
      expect(pinned.spreadMm, closeTo(0.033360, 1e-6));
    });

    test('the horizontal force the column takes is the thrust, not a load', () {
      // M_top / h = 80.395889 / 4 = 20.098972 kN, and with no lateral load on
      // the frame that is the beam's own thrust on the joint.
      expect(pinned.columnShearKN, closeTo(20.098972, 1e-6));
      expect(fixed.columnShearKN, closeTo(33.253733000, 1e-6));
    });
  });
}
