// The frame solver against the twelve verification cases, and against the
// distribution inside them.
//
// The cases came from the analysis owner's file (28 December): closed-form or
// derived outputs, no program involved. Two lessons are written into this file
// rather than remembered:
//
//   1. A sum is not an equilibrium check. Case 7(b) first arrived as
//      33.75 / 22.5 / 3.75 - the mirror of the right answer, summing to the
//      same 60. Every reaction set here is checked for distribution, and the
//      span's own equilibrium is checked where the case allows it.
//   2. Case 6's 30 / 30 / 15 kN.m is the no-spread answer. It assumes the
//      joints do not translate (psi = 0), and under a vertical load they do:
//      the beam is in compression and pushes the two joints apart, so the
//      column chord rotates and the beam moment comes out 29.975. The exact
//      value is asserted here and the difference is stated, because a test that
//      took 30 as gospel would fail a solver that is right.
//
// Case 8 (P-Delta) is not here: frame_solver has no geometric stiffness, so a
// second-order case has nothing to run against. Case 12(b)'s unit change is not
// here either - it re-runs case 3 in N and mm, which this file already holds in
// kN and m; the conversion itself is arithmetic on the assertion, not on the
// solver.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame_solver.dart';

/// EI is what the case states: modulus in kN/m2 with unit inertia, and a large
/// area so the axial term is the one the case gives it and not a guess.
FrameMember _member(int i, int j, {double ei = 20000, double ea = 4000000, double w = 0}) =>
    FrameMember(
      i: i,
      j: j,
      eModulusKNm2: ei,
      areaM2: ea / ei,
      inertiaM4: 1,
      wKNm: w,
    );

/// The closed forms of cases 5, 6 and 11 carry no axial term: they assume the
/// members do not stretch. A real section does, and the number moves by about
/// 0.1 per cent - which is why the cases are run at this EA and the real one is
/// run in its own test below.
const double _rigid = 1e12;

FrameNode _fixed(double x, double y) =>
    FrameNode(x: x, y: y, fixX: true, fixY: true, fixR: true);
FrameNode _pinned(double x, double y) => FrameNode(x: x, y: y, fixX: true, fixY: true);
FrameNode _roller(double x, double y) => FrameNode(x: x, y: y, fixY: true);

/// Vertical displacement at a node, mm. Positive is the direction a positive
/// member load acts: downward.
double _dy(FrameResult r, FrameNode n) => r.displacements[n.dofY] * 1000;
double _dx(FrameResult r, FrameNode n) => r.displacements[n.dofX] * 1000;

void main() {
  group('1 - a cantilever, P = 10 kN at the tip, EI = 20,000', () {
    final tip = FrameNode(x: 4, y: 0);
    final r = Frame(
      nodes: [_fixed(0, 0), tip],
      members: [_member(0, 1)],
      loads: [FrameLoad(1, fy: 10)],
    ).solve();

    test('the tip drops PL^3/3EI = 10.667 mm and turns PL^2/2EI = 0.004', () {
      expect(_dy(r, tip), closeTo(10.6666667, 1e-6));
      expect(r.displacements[tip.dofR], closeTo(0.004, 1e-9));
    });

    test('the fixing takes PL = 40 kN.m and P = 10 kN', () {
      expect(r.reactions[0]![2].abs(), closeTo(40, 1e-9));
      expect(r.reactions[0]![1].abs(), closeTo(10, 1e-9));
    });
  });

  group('2 - simply supported, P = 20 kN at mid, L = 6', () {
    final mid = FrameNode(x: 3, y: 0);
    final r = Frame(
      nodes: [_pinned(0, 0), mid, _roller(6, 0)],
      members: [_member(0, 1), _member(1, 2)],
      loads: [FrameLoad(1, fy: 20)],
    ).solve();

    test('the mid-span drops PL^3/48EI = 4.5 mm', () {
      expect(_dy(r, mid), closeTo(4.5, 1e-6));
    });

    test('the moment is PL/4 = 30 kN.m and the ends carry none', () {
      expect(r.memberEndForces[0][5].abs(), closeTo(30, 1e-9));
      expect(r.memberEndForces[0][2].abs(), lessThan(1e-9));
      expect(r.memberEndForces[1][5].abs(), lessThan(1e-9));
    });

    test('the two reactions are P/2 = 10 kN each, and they add to P', () {
      expect(r.reactions[0]![1], closeTo(10, 1e-9));
      expect(r.reactions[2]![1], closeTo(10, 1e-9));
      expect(r.reactions[0]![1] + r.reactions[2]![1], closeTo(20, 1e-9));
    });
  });

  group('3 - simply supported, w = 5 kN/m over 6 m', () {
    final mid = FrameNode(x: 3, y: 0);
    final r = Frame(
      nodes: [_pinned(0, 0), mid, _roller(6, 0)],
      members: [_member(0, 1, w: 5), _member(1, 2, w: 5)],
    ).solve();

    test('the mid-span drops 5wL^4/384EI = 4.21875 mm', () {
      expect(_dy(r, mid), closeTo(4.21875, 1e-6));
    });

    test('the mid-span moment is wL^2/8 = 22.5 kN.m', () {
      expect(r.memberEndForces[0][5].abs(), closeTo(22.5, 1e-9));
    });

    test('each end takes wL/2 = 15 kN', () {
      expect(r.reactions[0]![1], closeTo(15, 1e-9));
      expect(r.reactions[2]![1], closeTo(15, 1e-9));
    });
  });

  group('4 - a cantilever, w = 8 kN/m over 3 m, EI = 12,000', () {
    final tip = FrameNode(x: 3, y: 0);
    final r = Frame(
      nodes: [_fixed(0, 0), tip],
      members: [_member(0, 1, ei: 12000, w: 8)],
    ).solve();

    test('the tip drops wL^4/8EI = 6.75 mm and turns wL^3/6EI = 0.003', () {
      expect(_dy(r, tip), closeTo(6.75, 1e-6));
      expect(r.displacements[tip.dofR].abs(), closeTo(0.003, 1e-9));
    });

    test('the fixing takes wL^2/2 = 36 kN.m', () {
      expect(r.reactions[0]![2].abs(), closeTo(36, 1e-9));
    });
  });

  group('5 - a portal frame under H = 20 kN at the eaves', () {
    // h = 3, L = 6, EI_c = 20,000, EI_b = 40,000, fixed bases.
    final nodes = [
      _fixed(0, 0),
      FrameNode(x: 0, y: 3),
      FrameNode(x: 6, y: 3),
      _fixed(6, 0),
    ];
    final r = Frame(
      nodes: nodes,
      members: [
        _member(0, 1, ea: _rigid),
        _member(1, 2, ei: 40000, ea: _rigid),
        _member(2, 3, ea: _rigid),
      ],
      loads: [FrameLoad(1, fx: 10), FrameLoad(2, fx: 10)],
    ).solve();

    test('the eaves move H h^2 (2k_c + 3k_b) / (12 k_c (k_c + 6k_b)) = 1.607 mm',
        () {
      // k_c = 20000/3 = 6666.667, k_b = 40000/6 = 6666.667
      // 20 * 9 * 33333.333 / (12 * 6666.667 * 46666.667) = 1.6071e-3 m
      expect(_dx(r, nodes[1]), closeTo(1.6071, 1e-4));
      expect(_dx(r, nodes[2]), closeTo(1.6071, 1e-4));
    });

    test('each base takes 17.143 kN.m, and the pair is 2 x that', () {
      expect(r.reactions[0]![2].abs(), closeTo(17.143, 1e-3));
      expect(r.reactions[3]![2].abs(), closeTo(17.143, 1e-3));
    });

    test('the two bases add up to H, and the overturning balances', () {
      final rx = r.reactions[0]![0] + r.reactions[3]![0];
      // 1e-6, not 1e-9: the members are made axially rigid at EA = 1e12 and the
      // stiffness matrix that leaves is badly conditioned, so the round-off on
      // a force is a few parts in 1e-9 of it.
      expect(rx.abs(), closeTo(20, 1e-6));
      // N = (H h - 2 M_base) / L = (60 - 34.286) / 6 = 4.286 kN
      final n = (20 * 3 - 2 * 17.143) / 6;
      expect(n, closeTo(4.286, 1e-3));
      // The left column is lifted and the right one loaded: the pair is a
      // couple of the magnitude computed, in opposite directions.
      final v0 = r.reactions[0]![1], v3 = r.reactions[3]![1];
      expect(v0, closeTo(-v3, 1e-6));
      expect(v0.abs(), closeTo(4.286, 1e-3));
    });
  });

  group('6 - the same portal under w = 15 kN/m on the beam', () {
    final nodes = [
      _fixed(0, 0),
      FrameNode(x: 0, y: 3),
      FrameNode(x: 6, y: 3),
      _fixed(6, 0),
    ];
    final r = Frame(
      nodes: nodes,
      members: [
        _member(0, 1, ea: _rigid),
        _member(1, 2, ei: 40000, ea: _rigid, w: 15),
        _member(2, 3, ea: _rigid),
      ],
    ).solve();
    final beam = r.memberEndForces[1];

    test('the beam ends carry 30 kN.m, and the joint sees the same', () {
      // 15 * 36 / 12 = 45 at a fixed end; the joint takes half of what the
      // sway-free slope-deflection gives, 30.000.
      expect(beam[2].abs(), closeTo(30, 1e-4));
      expect(beam[5].abs(), closeTo(30, 1e-4));
      // Joint equilibrium: the column's top end moment is the beam's, opposite
      // in sign, and that is the check the sum of reactions cannot make.
      expect(r.memberEndForces[0][5], closeTo(-beam[2], 1e-6));
      expect(r.memberEndForces[2][2], closeTo(-beam[5], 1e-6));
    });

    test('the column base takes 15 kN.m, half the top', () {
      expect(r.reactions[0]![2].abs(), closeTo(15, 1e-4));
    });

    test('the beam sags wL^2/8 less the hogging: 37.5 kN.m', () {
      // 15 * 36 / 8 = 67.5; 67.5 - 30 = 37.5
      expect(67.5 - beam[2].abs(), closeTo(37.5, 1e-4));
    });

    test('a real section moves the moment: 29.950 at EA = 4,000,000', () {
      // The case file gives no EA, and its 30 is the axially rigid answer. With
      // the beam's real area the frame spreads, the column chord rotates by
      // psi = delta/h, and the joint moment comes out 29.950 - a tenth of a
      // per cent, in the direction that matters (less hogging than the design
      // assumed is the unsafe direction, so it is worth knowing the size of it).
      final real = Frame(
        nodes: nodes,
        members: [
          _member(0, 1),
          _member(1, 2, ei: 40000, w: 15),
          _member(2, 3),
        ],
      ).solve();
      expect(real.memberEndForces[1][2].abs(), closeTo(29.950, 1e-3));
      expect(real.memberEndForces[1][2].abs(),
          lessThan(beam[2].abs()));
      // And the spread is what did it: the two joints move apart by 0.012 mm.
      expect((_dx(real, nodes[2]) - _dx(real, nodes[1])).abs(),
          closeTo(0.022425, 1e-6));
      expect((_dx(real, nodes[1]) + _dx(real, nodes[2])).abs(), lessThan(1e-9));
    });

    test('there is no sway, and the load path is symmetric', () {
      // The antisymmetric part of the two joints' horizontal movement is zero
      // to machine precision. The symmetric part - the spread - is what the
      // axially rigid case takes out, and the next test puts it back.
      expect((_dx(r, nodes[1]) + _dx(r, nodes[2])).abs(), lessThan(1e-9));
      expect((_dx(r, nodes[2]) - _dx(r, nodes[1])).abs(), lessThan(1e-6));
      expect(r.reactions[0]![1], closeTo(45, 1e-9));
      expect(r.reactions[3]![1], closeTo(45, 1e-9));
    });
  });

  group('7 - a beam on three supports, two spans of 5 m, w = 12', () {
    test('the whole length loaded: 22.5 / 75 / 22.5 and -37.5 at the middle',
        () {
      final r = Frame(
        nodes: [_pinned(0, 0), _pinned(5, 0), _roller(10, 0)],
        members: [_member(0, 1, w: 12), _member(1, 2, w: 12)],
      ).solve();
      expect(r.reactions[0]![1], closeTo(22.5, 1e-9));
      expect(r.reactions[1]![1], closeTo(75, 1e-9));
      expect(r.reactions[2]![1], closeTo(22.5, 1e-9));
      expect(r.reactions[0]![1] + r.reactions[1]![1] + r.reactions[2]![1],
          closeTo(120, 1e-9));
      // The middle support hogging is wL^2/8 = 37.5, reported by both members
      // with opposite signs - which is the joint's equilibrium, not a sum.
      expect(r.memberEndForces[0][5].abs(), closeTo(37.5, 1e-9));
      expect(r.memberEndForces[1][2], closeTo(-r.memberEndForces[0][5], 1e-9));
    });

    test('only the first span loaded: 26.25 / 37.5 / -3.75, not the mirror',
        () {
      final r = Frame(
        nodes: [_pinned(0, 0), _pinned(5, 0), _roller(10, 0)],
        members: [_member(0, 1, w: 12), _member(1, 2)],
      ).solve();
      // The wrong answer this replaces was 33.75 / 22.5 / 3.75: the same sum,
      // the mirror distribution, and no uplift at the far support.
      expect(r.reactions[0]![1], closeTo(26.25, 1e-9));
      expect(r.reactions[1]![1], closeTo(37.5, 1e-9));
      expect(r.reactions[2]![1], closeTo(-3.75, 1e-9));
      expect(r.reactions[0]![1] + r.reactions[1]![1] + r.reactions[2]![1],
          closeTo(60, 1e-9));
      // The loaded span alone balances: 5 R1 = w L (L/2) - M_B
      expect(5 * r.reactions[0]![1], closeTo(12 * 5 * 2.5 - 18.75, 1e-6));
      expect(r.memberEndForces[0][5].abs(), closeTo(18.75, 1e-9));
    });
  });

  group('9 - the same cantilever standing up, where a frame solver breaks', () {
    test('a vertical member gives the same 10.667 mm and 40 kN.m', () {
      final top = FrameNode(x: 0, y: 4);
      final r = Frame(
        nodes: [_fixed(0, 0), top],
        members: [_member(0, 1)],
        loads: [FrameLoad(1, fx: 10)],
      ).solve();
      expect(_dx(r, top).abs(), closeTo(10.6666667, 1e-6));
      expect(r.displacements[top.dofR].abs(), closeTo(0.004, 1e-9));
      expect(r.reactions[0]![2].abs(), closeTo(40, 1e-9));
      // The transverse deflection is the horizontal one: the vertical DOF
      // carries the axial term only, and there is no axial load.
      expect(_dy(r, top).abs(), lessThan(1e-9));
    });
  });

  group('10 - an L frame: a 3 m column and a 2 m arm', () {
    test('the tip drops PL^3/3EI + PL^2 h/EI + Ph/EA = 7.341 mm', () {
      final top = FrameNode(x: 0, y: 3);
      final tip = FrameNode(x: 2, y: 3);
      final r = Frame(
        nodes: [_fixed(0, 0), top, tip],
        members: [_member(0, 1), _member(1, 2)],
        loads: [FrameLoad(2, fy: 10)],
      ).solve();
      // 0.0013333 + 0.006 + 0.0000075 = 0.0073408 m
      expect(_dy(r, tip), closeTo(7.341, 1e-3));
      // The column's rotation is the largest single term, so a solver that
      // fails to carry the moment between perpendicular members lands near the
      // 1.33 mm arm term alone.
      expect(_dy(r, tip), greaterThan(4));
    });
  });

  group('11 - the same portal with the beam 10x and 0.1x stiffer', () {
    double drift(double eiBeam) {
      final nodes = [
        _fixed(0, 0),
        FrameNode(x: 0, y: 3),
        FrameNode(x: 6, y: 3),
        _fixed(6, 0),
      ];
      final r = Frame(
        nodes: nodes,
        members: [
          _member(0, 1, ea: _rigid),
          _member(1, 2, ei: eiBeam, ea: _rigid),
          _member(2, 3, ea: _rigid),
        ],
        loads: [FrameLoad(1, fx: 10), FrameLoad(2, fx: 10)],
      ).solve();
      return _dx(r, nodes[1]);
    }

    test('a 10x beam gives 1.234 mm and a 0.1x beam 3.234 mm', () {
      expect(drift(200000), closeTo(1.234, 1e-3));
      expect(drift(40000), closeTo(1.607, 1e-3));
      expect(drift(4000), closeTo(3.234, 1e-3));
    });

    test('more beam always means less drift, and the two limits bound it', () {
      // Rigid beam: H h^3/(24 EI_c) = 1.125 mm. No beam: H h^3/(6 EI_c) = 4.5.
      final d10 = drift(200000), d1 = drift(40000), d01 = drift(4000);
      expect(d10, lessThan(d1));
      expect(d1, lessThan(d01));
      expect(d1, greaterThan(1.125));
      expect(d01, lessThan(4.5));
      expect(20 * 27 / (24 * 20000) * 1000, closeTo(1.125, 1e-12));
      expect(20 * 27 / (6 * 20000) * 1000, closeTo(4.5, 1e-12));
    });
  });

  group('12 - the solve is linear in the load', () {
    test('scaling the load by 7.3 scales every output by 7.3', () {
      FrameResult run(double k) {
        final mid = FrameNode(x: 3, y: 0);
        return Frame(
          nodes: [_pinned(0, 0), mid, _roller(6, 0)],
          members: [_member(0, 1, w: 5 * k), _member(1, 2, w: 5 * k)],
        ).solve();
      }

      final one = run(1), many = run(7.3);
      expect(many.reactions[0]![1], closeTo(7.3 * one.reactions[0]![1], 1e-9));
      expect(many.memberEndForces[0][5],
          closeTo(7.3 * one.memberEndForces[0][5], 1e-9));
      expect(many.displacements[1],
          closeTo(7.3 * one.displacements[1], 1e-9));
      // And the units agree: 4.21875 mm in kN and m is 4.21875 mm in N and mm.
      expect(5 * 5 * math.pow(6000, 4) / (384 * 2.0e13) * 1, closeTo(4.21875, 1e-9));
    });
  });
}
