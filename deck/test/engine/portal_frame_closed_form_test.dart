// The portal frame against a hand solution, written out here.
//
// portal_frame_engine (1074 lines) solves its frame with the app's general
// stiffness solver, lib/frame_solver.dart. This file solves the same frame a
// second way - by hand, as two unknowns - and hard-codes the result. The two
// derivations share no code, so agreement is a cross-check and not a
// repetition.
//
// The frame: one bay L = 6 m, height h = 4 m, beam 250 x 600, column
// 300 x 500, uniform w = dead 20 + live 10 = 30 kN/m on the beam, E = 4400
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
//   M_beam = wL^2/12 + (2EI_b/L) theta          = 60.638465 kN.m
//   M_col top = (2EI_c/h)(2 theta + 3 delta/h)  = 60.638465 kN.m  (the joint)
//   M_col base = (2EI_c/h)(theta + 3 delta/h)   = 30.053533 kN.m
//
// Pinned bases, the base moment eliminated (M_base = 0 gives
// M_top = (3EI_c/h)(theta + delta/h)):
//
//   theta = -9.733036e-4 rad,  delta = 1.137257e-5 m
//   M_beam = 54.815379 kN.m,  M_col top = 54.815379 kN.m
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

  group('fixed bases, w = 30 kN/m on a 6 m bay', () {
    test('the load is carried: 180 kN in, 180 kN out, 90 kN a column', () {
      expect(fixed.totalLoadKN, closeTo(180, 1e-9));
      expect(fixed.totalReactionKN, closeTo(180, 1e-9));
      expect(fixed.equilibriumRatio, closeTo(1, 1e-12));
      expect(fixed.columnAxialKN, closeTo(90, 1e-9));
    });

    test('the beam hogs 60.638465 kN.m at the joint axis', () {
      expect(fixed.beamEndMomentKNm, closeTo(60.638465, 1e-6));
    });

    test('the column top carries the beam moment and the base half of it', () {
      // Joint equilibrium: the monolithic joint has no applied moment, so the
      // column's top end moment is the beam's end moment.
      expect(fixed.columnTopMomentKNm, closeTo(60.638465, 1e-6));
      // Base: 30.053533 and not 30.3193, because the column also rotates by the
      // chord psi = -delta/h as the bay widens.
      expect(fixed.columnBaseMomentKNm, closeTo(30.053533, 1e-6));
      expect(fixed.columnBaseMomentKNm, isNot(closeTo(60.638465 / 2, 1e-3)));
    });

    test('the mid-span is wL^2/8 less the hogging: 74.361535 kN.m', () {
      // 30 * 36 / 8 = 135; 135 - 60.638465 = 74.361535
      expect(fixed.beamMidspanMomentKNm, closeTo(74.361535, 1e-6));
    });

    test('the beam shear is wL/2 = 90 kN and 82.5 kN at the column face', () {
      expect(fixed.beamShearKN, closeTo(90, 1e-9));
      // 90 - 30 * 0.25 = 82.5, half the column's 500 mm depth in from the axis.
      expect(fixed.beamShearAtFaceKN, closeTo(82.5, 1e-9));
    });

    test('a symmetric frame under a symmetric load does not sway', () {
      expect(fixed.swayMm.abs(), lessThan(1e-9));
      // What it does do is widen: 2 delta = 0.037632 mm.
      expect(fixed.spreadMm, closeTo(0.037632, 1e-6));
    });
  });

  group('pinned bases, the same frame', () {
    test('the base moment is zero, not a small number', () {
      expect(pinned.columnBaseMomentKNm, 0.0);
    });

    test('the beam hogs 54.815379 kN.m and the column top carries it', () {
      expect(pinned.beamEndMomentKNm, closeTo(54.815379, 1e-6));
      expect(pinned.columnTopMomentKNm, closeTo(54.815379, 1e-6));
    });

    test('a pinned base bends the beam less and the span more', () {
      // 135 - 54.815379 = 80.184621
      expect(pinned.beamMidspanMomentKNm, closeTo(80.184621, 1e-6));
      expect(pinned.beamMidspanMomentKNm, greaterThan(fixed.beamMidspanMomentKNm));
    });

    test('the load path is unchanged: 180 kN in, 90 kN a column, no sway', () {
      expect(pinned.totalReactionKN, closeTo(180, 1e-9));
      expect(pinned.columnAxialKN, closeTo(90, 1e-9));
      expect(pinned.swayMm.abs(), lessThan(1e-9));
      expect(pinned.spreadMm, closeTo(0.022745, 1e-6));
    });

    test('the horizontal force the column takes is the thrust, not a load', () {
      // M_top / h = 54.815379 / 4 = 13.703845 kN, and with no lateral load on
      // the frame that is the beam's own thrust on the joint.
      expect(pinned.columnShearKN, closeTo(13.703845, 1e-6));
      expect(fixed.columnShearKN, closeTo(22.673000, 1e-6));
    });
  });
}
