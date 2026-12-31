// The kernel against closed forms and against itself, on the three shapes the
// tools tab opens with: a beam under a uniform load, a beam under a central
// point load, and a cantilever with its load at the tip.
//
// The first three tests are the classical results and they are written as the
// formulas, not as the numbers a previous run printed: M = wL^2/8, delta =
// 5wL^4/384EI, M = PL/4, delta = PL^3/48EI, M_fix = -PL, delta_tip = -PL^3/3EI.
// A test that pins a printed number passes when the engine and the number are
// wrong together.
//
// The last two are the ones that matter for what was added: a load inside a
// member that has no node under it, and a couple inside a member. The mesh
// test is the only one that can catch a kernel that quietly needs a node under
// every load, because statics gives one answer for one structure and says
// nothing about how it was meshed.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/stiffness_kernel.dart';

const double kE = 3.0e7; // kN/m^2
const double kA = 0.09; // m^2
const double kI = 1.0e-3; // m^4

/// A simply supported beam of [l] with a node every [panel] metres.
KModel simplySupported(double l, {double panel = 1.0}) {
  final KModel m = KModel();
  final int n = math.max(1, (l / panel).round());
  for (int i = 0; i <= n; i++) {
    final double x = l * i / n;
    m.addNode(x, 0, fixX: i == 0, fixY: i == 0 || i == n);
  }
  for (int i = 0; i < n; i++) {
    m.addMember(i, i + 1, kE, kA, kI);
  }
  return m;
}

void main() {
  group('a simply supported beam under a uniform load', () {
    const double l = 6.0, w = 10.0;
    test('M at midspan is wL^2/8', () {
      final KModel m = simplySupported(l);
      for (int i = 0; i < 6; i++) {
        m.addUdl(i, 0, l / 6, -w);
      }
      final KResult r = solveKernel(m);
      // station 3.0 sits at the joint between members 2 and 3, so it is read on
      // the member that ends there: the moment is continuous at a joint with no
      // applied couple, and reading it on the wrong side is how a right-support
      // shear once came out as zero.
      // asked in global coordinates, which is how a screen asks; the kernel
      // converts to a member-local station itself
      expect(sectionAtGlobal(r, l / 2, side: SectionSide.right).m,
          closeTo(w * l * l / 8, 1e-9));
      expect(r.reaction(0, 1), closeTo(w * l / 2, 1e-9));
      expect(r.reaction(6, 1), closeTo(w * l / 2, 1e-9));
    });

    test('the midspan deflection is 5wL^4/384EI, downward', () {
      final KModel m = simplySupported(l);
      for (int i = 0; i < 6; i++) {
        m.addUdl(i, 0, l / 6, -w);
      }
      final KResult r = solveKernel(m);
      final double expected = -5 * w * math.pow(l, 4) / (384 * kE * kI);
      // deflectionAt takes a member-local station: member 2 spans 2.0..3.0, so
      // the midspan of the beam is station 1.0 on that member. The global
      // helper exists for sections; a deflection is read on one member.
      final int mi = r.memberAtGlobalX(l / 2);
      expect(deflectionAt(r, mi, 1.0), closeTo(expected, 1e-9));
    });
  });

  group('a simply supported beam under a central point load', () {
    const double l = 6.0, p = 50.0;
    test('M at midspan is PL/4 and the deflection is PL^3/48EI', () {
      final KModel m = simplySupported(l);
      m.addLoad(3, fy: -p);
      final KResult r = solveKernel(m);
      expect(sectionAtGlobal(r, l / 2, side: SectionSide.right).m,
          closeTo(p * l / 4, 1e-9));
      expect(r.reaction(0, 1), closeTo(p / 2, 1e-9));
      final int mi = r.memberAtGlobalX(l / 2);
      expect(deflectionAt(r, mi, 1.0),
          closeTo(-p * math.pow(l, 3) / (48 * kE * kI), 1e-9));
    });
  });

  group('a cantilever with its load at the tip', () {
    const double l = 3.0, p = 20.0;
    test('the fixed end hogs by PL and the tip drops by PL^3/3EI', () {
      final KModel m = KModel();
      m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
      m.addNode(l, 0);
      m.addMember(0, 1, kE, kA, kI);
      m.addLoad(1, fy: -p);
      final KResult r = solveKernel(m);
      // internal moment at the fixed end: hogging is negative in the kernel's
      // sagging-positive convention.
      expect(sectionForces(r, 0, 0)[2], closeTo(-p * l, 1e-9));
      expect(deflectionAt(r, 0, l),
          closeTo(-p * math.pow(l, 3) / (3 * kE * kI), 1e-9));
    });
  });

  group('a point load inside a member, with no node under it', () {
    const double l = 6.0, p = 20.0, a = 2.0;

    test('R_A = P(L-a)/L, R_B = Pa/L and M = Pab/L at the load', () {
      final KModel m = KModel();
      m.addNode(0, 0, fixX: true, fixY: true);
      m.addNode(l, 0, fixY: true);
      m.addMember(0, 1, kE, kA, kI);
      m.addPoint(0, a, -p);
      final KResult r = solveKernel(m);
      expect(r.reaction(0, 1), closeTo(p * (l - a) / l, 1e-9));
      expect(r.reaction(1, 1), closeTo(p * a / l, 1e-9));
      expect(sectionForces(r, 0, a)[2], closeTo(p * a * (l - a) / l, 1e-9));
    });

    test('the same beam meshed with a node at the load gives the same answer', () {
      final KModel one = KModel();
      one.addNode(0, 0, fixX: true, fixY: true);
      one.addNode(l, 0, fixY: true);
      one.addMember(0, 1, kE, kA, kI);
      one.addPoint(0, a, -p);

      final KModel two = KModel();
      two.addNode(0, 0, fixX: true, fixY: true);
      two.addNode(a, 0);
      two.addNode(l, 0, fixY: true);
      two.addMember(0, 1, kE, kA, kI);
      two.addMember(1, 2, kE, kA, kI);
      two.addLoad(1, fy: -p);

      final KResult rOne = solveKernel(one), rTwo = solveKernel(two);
      // 1e-12, not 1e-9: both models are the same arithmetic on the same
      // matrix, so any difference at all is a modelling defect and not
      // round-off. A looser tolerance here would let a wrong element load
      // vector through.
      expect(sectionForces(rOne, 0, a)[2],
          closeTo(sectionForces(rTwo, 0, a)[2], 1e-12));
      expect(rOne.reaction(0, 1), closeTo(rTwo.reaction(0, 1), 1e-12));
      expect(rOne.reaction(1, 1), closeTo(rTwo.reaction(2, 1), 1e-12));
    });

    test('a load outside the member is refused by name, not clamped', () {
      final KModel m = KModel();
      m.addNode(0, 0, fixX: true, fixY: true);
      m.addNode(l, 0, fixY: true);
      m.addMember(0, 1, kE, kA, kI);
      m.addPoint(0, 7.5, -p);
      expect(
          () => solveKernel(m),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R06')));
    });
  });

  group('a couple applied inside a member', () {
    const double l = 6.0, m0 = 30.0, a = 2.0;

    test('R_A = +M0/L, R_B = -M0/L, and M drops by M0 across the section', () {
      final KModel m = KModel();
      m.addNode(0, 0, fixX: true, fixY: true);
      m.addNode(l, 0, fixY: true);
      m.addMember(0, 1, kE, kA, kI);
      m.addCouple(0, a, m0);
      final KResult r = solveKernel(m);
      expect(r.reaction(0, 1), closeTo(m0 / l, 1e-9));
      expect(r.reaction(1, 1), closeTo(-m0 / l, 1e-9));
      // left of the couple: M0*x/L. Right of it: M0*x/L - M0. The station is
      // the same number on both lines and the side is named, so the drop is
      // stated by the caller instead of hidden behind an epsilon.
      final KSection left =
          sectionAt(r, 0, a, side: SectionSide.left);
      final KSection right =
          sectionAt(r, 0, a, side: SectionSide.right);
      expect(left.m, closeTo(m0 * a / l, 1e-9));
      expect(right.m, closeTo(m0 * a / l - m0, 1e-9));
      expect(left.station, a);
      expect(right.station, a);
      // the drop across the section is the applied couple, with its sign
      expect(left.m - right.m, closeTo(m0, 1e-9));
      expect(sectionForces(r, 0, l)[2], closeTo(0, 1e-9));
    });
  });
}
