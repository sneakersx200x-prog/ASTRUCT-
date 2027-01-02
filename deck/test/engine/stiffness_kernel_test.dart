// The kernel against the reference file: nineteen cases, 222 quantities, and
// the thirteen inputs it must refuse.
//
// Every failure prints `C07.x_M_max`-style, not `failed`: the whole point of the
// reference is that a wrong number is named, so the reader can go and look at
// that one quantity instead of re-reading a case.
//
// A case is checked by walking the reference file's own list of quantities for
// it. A quantity the kernel does not produce is a failure, not a skip: a test
// that checks the numbers it happens to have would have passed C02 at 10 of 11
// and nobody would have seen the missing one.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/arch_kernel.dart';
import 'package:astruct/engine/design/analysis/stiffness_kernel.dart';

Map<String, dynamic> _reference() {
  final File f = File('test/reference/structural-cases.json');
  expect(f.existsSync(), isTrue, reason: 'the reference file is in the tree');
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

Map<String, dynamic> _case(Map<String, dynamic> ref, String id) {
  for (final dynamic raw in ref['cases'] as List<dynamic>) {
    final Map<String, dynamic> c = raw as Map<String, dynamic>;
    if (c['id'] == id) return c;
  }
  fail('the reference file has no case $id');
}

double _input(Map<String, dynamic> c, String name) =>
    ((c['inputs'] as Map<String, dynamic>)[name] as num).toDouble();

/// Check every quantity the case declares, and fail on any the kernel omitted.
void _checkAll(Map<String, dynamic> c, Map<String, double?> got) {
  final String id = c['id'] as String;
  for (final dynamic raw in c['quantities'] as List<dynamic>) {
    final Map<String, dynamic> q = raw as Map<String, dynamic>;
    final String name = q['name'] as String;
    final double want = (q['value'] as num).toDouble();
    final double tol = (q['tol'] as num).toDouble();
    final double? actual = got[name];
    expect(actual, isNotNull,
        reason: '$id.$name: the kernel produced nothing for it');
    expect((actual! - want).abs() <= tol * math.max(1, want.abs()), isTrue,
        reason: '$id.$name: expected $want, kernel gave $actual');
  }
}

/// The forces a node's members put on it, summed, and the same numbers one
/// member at a time so a failure can print both ends of the joint.
///
/// A member's end forces are local: N along its own axis, V across it, M about
/// it. They are the forces the node applies to the member, so they are turned
/// into global components here with the member's own c and s - no member is
/// assumed horizontal or vertical.
({double fx, double fy, double m, List<String> ends}) _endsAtNode(
    KResult r, int node) {
  double fx = 0, fy = 0, m = 0;
  final List<String> ends = <String>[];
  for (int mi = 0; mi < r.members.length; mi++) {
    final KMemberState st = r.members[mi];
    final int end;
    if (st.iNode == node) {
      end = 0;
    } else if (st.jNode == node) {
      end = 1;
    } else {
      continue;
    }
    final double n = st.endForces[3 * end];
    final double v = st.endForces[3 * end + 1];
    final double mm = st.endForces[3 * end + 2];
    final double gx = st.c * n - st.s * v;
    final double gy = st.s * n + st.c * v;
    fx += gx;
    fy += gy;
    m += mm;
    ends.add('member $mi ${end == 0 ? 'i' : 'j'}: N ${n.toStringAsFixed(6)} '
        'V ${v.toStringAsFixed(6)} M ${mm.toStringAsFixed(6)} -> '
        'Fx ${gx.toStringAsFixed(6)} Fy ${gy.toStringAsFixed(6)}');
  }
  return (fx: fx, fy: fy, m: m, ends: ends);
}

/// The nodal load applied at a node, summed over the model's own load list.
({double fx, double fy, double m}) _appliedAt(KModel model, int node) {
  double fx = 0, fy = 0, m = 0;
  for (final KNodalLoad l in model.nodal) {
    if (l.node != node) continue;
    fx += l.fx;
    fy += l.fy;
    m += l.mz;
  }
  return (fx: fx, fy: fy, m: m);
}

/// The gap at one node between what its members carry and what is applied
/// there, in the three global components, as (fx, fy, m).
({double fx, double fy, double m}) _nodeGap(KResult r, int node) {
  final ({double fx, double fy, double m, List<String> ends}) at =
      _endsAtNode(r, node);
  final ({double fx, double fy, double m}) ap = _appliedAt(r.model, node);
  return (
    fx: at.fx - ap.fx - r.reaction(node, 0),
    fy: at.fy - ap.fy - r.reaction(node, 1),
    m: at.m - ap.m - r.reaction(node, 2),
  );
}

/// The guard: at every node of the model, the sum of the member end forces is
/// the applied load plus the support's reaction, in all three components.
///
/// At a node whose rotation is free the reaction is zero, so the third line is
/// the joint's moment continuity - the moment one member brings in is the
/// moment the other takes out. At a node whose translation is free the first
/// two lines are the force balance. A support holds the residual, and the guard
/// reads it from the same solve rather than assuming it away.
///
/// Nothing here is chosen: every node of the model is checked, and every member
/// that names the node as an end is summed. A case that quietly dropped a
/// member would fail on the node that member leaves.
void _checkNodes(KResult r, String id) {
  for (int n = 0; n < r.model.nodes.length; n++) {
    final ({double fx, double fy, double m}) gap = _nodeGap(r, n);
    final ({double fx, double fy, double m, List<String> ends}) at =
        _endsAtNode(r, n);
    final ({double fx, double fy, double m}) ap = _appliedAt(r.model, n);
    final List<String> name = <String>['Fx', 'Fy', 'M'];
    final List<double> values = <double>[gap.fx, gap.fy, gap.m];
    for (int d = 0; d < 3; d++) {
      expect(values[d].abs() < 1e-6, isTrue,
          reason: '$id node $n ${name[d]}: members gave '
              '${d == 0 ? at.fx : d == 1 ? at.fy : at.m}, applied '
              '${d == 0 ? ap.fx : d == 1 ? ap.fy : ap.m}, reaction '
              '${r.reaction(n, d)}, gap ${values[d]}. '
              'Ends: ${at.ends.join(' | ')}');
    }
  }
}

typedef Support = ({bool fixX, bool fixY, bool fixR});

/// A chain of nodes on one line, with the supports the case names.
({KModel model, List<int> nodes}) _beam(
  List<double> stations,
  Map<double, Support> supports, {
  required double ei,
  double e = 3.0e7,
  double a = 0.09,
}) {
  final KModel m = KModel();
  final List<int> idx = <int>[];
  for (final double x in stations) {
    final Support? s = supports[x];
    idx.add(m.addNode(x, 0,
        fixX: s?.fixX ?? false, fixY: s?.fixY ?? false, fixR: s?.fixR ?? false));
  }
  for (int i = 0; i + 1 < stations.length; i++) {
    m.addMember(idx[i], idx[i + 1], e, a, ei / e,
        tag: '${stations[i]}-${stations[i + 1]}');
  }
  return (model: m, nodes: idx);
}

const Support _pin = (fixX: true, fixY: true, fixR: false);
const Support _roller = (fixX: false, fixY: true, fixR: false);
const Support _fixed = (fixX: true, fixY: true, fixR: true);

void main() {
  // Read in setUpAll: a call in the body of main() runs before the test zone
  // and throws OutsideTestException, which would hide every case behind it.
  late final Map<String, dynamic> ref;
  setUpAll(() {
    ref = _reference();
  });

  group('beams', () {
    test('C01 simply supported, central point load', () {
      final Map<String, dynamic> c = _case(ref, 'C01');
      final double l = _input(c, 'L_m'), p = _input(c, 'P_kN');
      final ({KModel model, List<int> nodes}) b =
          _beam(<double>[0, l / 2, l], <double, Support>{0: _pin, l: _roller},
              ei: _input(c, 'EI_kNm2'));
      b.model.addLoad(b.nodes[1], fy: -p);
      final KResult r = solveKernel(b.model);
      _checkAll(c, <String, double?>{
        'R_A': r.reaction(b.nodes[0], 1),
        'R_B': r.reaction(b.nodes[2], 1),
        'M_midspan': sectionForces(r, 0, l / 2)[2],
        'V_left_of_load': sectionForces(r, 0, l / 2)[1],
        'V_right_of_load': sectionForces(r, 1, 0)[1],
        'M_at_x_1.5': sectionForces(r, 0, 1.5)[2],
        'delta_midspan': deflectionAt(r, 0, l / 2),
        'stiff_delta_midspan': deflectionAt(r, 0, l / 2),
        'theta_A': r.displacement(b.nodes[0], 2),
        'stiff_theta_A': r.displacement(b.nodes[0], 2),
      });
    });

    test('C02 simply supported, uniform load', () {
      final Map<String, dynamic> c = _case(ref, 'C02');
      final double l = _input(c, 'L_m'), w = _input(c, 'w_kN_m');
      final ({KModel model, List<int> nodes}) b =
          _beam(<double>[0, l / 2, l], <double, Support>{0: _pin, l: _roller},
              ei: _input(c, 'EI_kNm2'));
      b.model.addUdl(0, 0, l / 2, -w);
      b.model.addUdl(1, 0, l / 2, -w);
      final KResult r = solveKernel(b.model);
      final int last = r.members.length - 1;
      _checkAll(c, <String, double?>{
        'R_A': r.reaction(b.nodes[0], 1),
        'R_B': r.reaction(b.nodes[2], 1),
        'M_midspan': sectionForces(r, 0, l / 2)[2],
        'V_at_support_left': sectionForces(r, 0, 0)[1],
        // the right support is the end of the LAST member, not of the first
        'V_at_support_right': sectionForces(r, last, r.members[last].length)[1],
        'delta_midspan': deflectionAt(r, 0, l / 2),
        'stiff_delta_midspan': deflectionAt(r, 0, l / 2),
        'theta_A': r.displacement(b.nodes[0], 2),
      });
    });

    test('C03 cantilever, tip point load', () {
      final Map<String, dynamic> c = _case(ref, 'C03');
      final double l = _input(c, 'L_m'), p = _input(c, 'P_kN');
      final ({KModel model, List<int> nodes}) b =
          _beam(<double>[0, l], <double, Support>{0: _fixed},
              ei: _input(c, 'EI_kNm2'));
      b.model.addLoad(b.nodes[1], fy: -p);
      final KResult r = solveKernel(b.model);
      _checkAll(c, <String, double?>{
        'R_A': r.reaction(b.nodes[0], 1),
        'M_fixity_internal': sectionForces(r, 0, 0)[2],
        'V_internal': sectionForces(r, 0, 0)[1],
        'delta_tip': deflectionAt(r, 0, l),
        'stiff_delta_tip': deflectionAt(r, 0, l),
        'theta_tip': r.displacement(b.nodes[1], 2),
      });
    });

    test('C04 cantilever, uniform load', () {
      final Map<String, dynamic> c = _case(ref, 'C04');
      final double l = _input(c, 'L_m'), w = _input(c, 'w_kN_m');
      final ({KModel model, List<int> nodes}) b =
          _beam(<double>[0, l], <double, Support>{0: _fixed},
              ei: _input(c, 'EI_kNm2'));
      b.model.addUdl(0, 0, l, -w);
      final KResult r = solveKernel(b.model);
      _checkAll(c, <String, double?>{
        'R_A': r.reaction(b.nodes[0], 1),
        'M_fixity_internal': sectionForces(r, 0, 0)[2],
        'delta_tip': deflectionAt(r, 0, l),
        'stiff_delta_tip': deflectionAt(r, 0, l),
        'theta_tip': r.displacement(b.nodes[1], 2),
      });
    });

    test('C05 simply supported, applied end moment', () {
      final Map<String, dynamic> c = _case(ref, 'C05');
      final double l = _input(c, 'L_m'), m0 = _input(c, 'M0_kNm');
      final ({KModel model, List<int> nodes}) b =
          _beam(<double>[0, l], <double, Support>{0: _pin, l: _roller},
              ei: _input(c, 'EI_kNm2'));
      b.model.addLoad(b.nodes[1], mz: m0);
      final KResult r = solveKernel(b.model);
      final ({double value, double station}) dd = maxDeflection(r, 0);
      final double atB = sectionForces(r, 0, l)[2];
      _checkAll(c, <String, double?>{
        'R_A': r.reaction(b.nodes[0], 1),
        'R_B': r.reaction(b.nodes[1], 1),
        'M_applied_at_B': m0,
        'M_at_B_internal': atB,
        'M_member_end_on_joint_at_B': -atB,
        'V_internal': sectionForces(r, 0, l / 2)[1],
        'delta_max': dd.value,
        'x_delta_max': dd.station,
        'stiff_delta_max': dd.value,
        'theta_A': r.displacement(b.nodes[0], 2),
        'theta_B': r.displacement(b.nodes[1], 2),
      });
    });

    test('C06 two equal spans, uniform load', () {
      final Map<String, dynamic> c = _case(ref, 'C06');
      final double l = _input(c, 'L_m'), w = _input(c, 'w_kN_m');
      final ({KModel model, List<int> nodes}) b = _beam(
          <double>[0, l, 2 * l],
          <double, Support>{0: _pin, l: _roller, 2 * l: _roller},
          ei: _input(c, 'EI_kNm2'));
      b.model.addUdl(0, 0, l, -w);
      b.model.addUdl(1, 0, l, -w);
      final KResult r = solveKernel(b.model);
      final ({double value, double station}) mm = maxMoment(r, 0);
      final ({double value, double station}) dd = maxDeflection(r, 0);
      _checkAll(c, <String, double?>{
        'R_A': r.reaction(b.nodes[0], 1),
        'R_B': r.reaction(b.nodes[1], 1),
        'R_C': r.reaction(b.nodes[2], 1),
        'M_at_B_internal': sectionForces(r, 0, l)[2],
        'M_max_positive': maxSagging(r, 0).value,
        'x_M_max': maxSagging(r, 0).station,
        'delta_max': dd.value,
        'x_delta_max': dd.station,
        'stiff_delta_max': dd.value,
      });
    });

    test('C07 propped cantilever, uniform load', () {
      final Map<String, dynamic> c = _case(ref, 'C07');
      final double l = _input(c, 'L_m'), w = _input(c, 'w_kN_m');
      final ({KModel model, List<int> nodes}) b =
          _beam(<double>[0, l], <double, Support>{0: _fixed, l: _roller},
              ei: _input(c, 'EI_kNm2'));
      b.model.addUdl(0, 0, l, -w);
      final KResult r = solveKernel(b.model);
      final ({double value, double station}) mm = maxMoment(r, 0);
      final ({double value, double station}) dd = maxDeflection(r, 0);
      _checkAll(c, <String, double?>{
        'R_A': r.reaction(b.nodes[0], 1),
        'R_B': r.reaction(b.nodes[1], 1),
        'M_at_A_internal': sectionForces(r, 0, 0)[2],
        'M_max_positive': maxSagging(r, 0).value,
        'x_M_max': maxSagging(r, 0).station,
        'delta_max': dd.value,
        'x_delta_max': dd.station,
        'stiff_delta_max': dd.value,
        'theta_B': r.displacement(b.nodes[1], 2),
      });
    });

    test('C15 two spans of unequal length', () {
      final Map<String, dynamic> c = _case(ref, 'C15');
      final double l1 = _input(c, 'L1_m'), l2 = _input(c, 'L2_m');
      final double w = _input(c, 'w_kN_m');
      final double ei = _input(c, 'EI_kNm2');

      ({KModel model, List<int> nodes}) build({required bool bothSpans}) {
        final ({KModel model, List<int> nodes}) b = _beam(
            <double>[0, l1, l1 + l2],
            <double, Support>{0: _pin, l1: _roller, l1 + l2: _roller},
            ei: ei);
        if (bothSpans) b.model.addUdl(0, 0, l1, -w);
        b.model.addUdl(1, 0, l2, -w);
        return b;
      }

      final ({KModel model, List<int> nodes}) b1 = build(bothSpans: true);
      final ({KModel model, List<int> nodes}) b2 = build(bothSpans: false);
      final KResult r1 = solveKernel(b1.model);
      final KResult r2 = solveKernel(b2.model);
      final int m9 = r1.memberAtGlobalX(9);
      _checkAll(c, <String, double?>{
        'R_A': r1.reaction(b1.nodes[0], 1),
        'R_B': r1.reaction(b1.nodes[1], 1),
        'R_C': r1.reaction(b1.nodes[2], 1),
        'M_at_B_internal': sectionForces(r1, 0, l1)[2],
        'M_at_x_3': sectionForces(r1, 0, 3)[2],
        'M_at_x_9': sectionForces(r1, m9, 9 - r1.model.nodes[r1.members[m9].iNode].x)[2],
        'case2_M_at_B_internal': sectionForces(r2, 0, l1)[2],
        'case2_R_A': r2.reaction(b2.nodes[0], 1),
        'case2_R_B': r2.reaction(b2.nodes[1], 1),
        'case2_R_C': r2.reaction(b2.nodes[2], 1),
        'stiff_R_B': r1.reaction(b1.nodes[1], 1),
        'stiff_R_B_case2': r2.reaction(b2.nodes[1], 1),
      });
    });

    test('C18 propped cantilever, six load types', () {
      final Map<String, dynamic> c = _case(ref, 'C18');
      final double l = _input(c, 'L_m'), p = _input(c, 'P_kN');
      final double a = _input(c, 'a_m'), w = _input(c, 'w_kN_m');
      final double pa = _input(c, 'partial_a_m'), pb = _input(c, 'partial_b_m');
      final double m0 = _input(c, 'M0_kNm');
      final double ei = _input(c, 'EI_kNm2');

      ({double rB, double mA}) run(List<double> stations,
          void Function(KModel, List<int>) loads) {
        final ({KModel model, List<int> nodes}) b =
            _beam(stations, <double, Support>{0: _fixed, l: _roller}, ei: ei);
        loads(b.model, b.nodes);
        final KResult r = solveKernel(b.model);
        return (
          rB: r.reaction(b.nodes.last, 1),
          mA: sectionForces(r, 0, 0)[2],
        );
      }

      final ({double rB, double mA}) point =
          run(<double>[0, a, l], (KModel m, List<int> n) => m.addLoad(n[1], fy: -p));
      final ({double rB, double mA}) udl =
          run(<double>[0, l], (KModel m, List<int> n) => m.addUdl(0, 0, l, -w));
      final ({double rB, double mA}) tri =
          run(<double>[0, l], (KModel m, List<int> n) => m.addUdl(0, 0, l, 0, -w));
      final ({double rB, double mA}) tri2 =
          run(<double>[0, l], (KModel m, List<int> n) => m.addUdl(0, 0, l, -w, 0));
      final ({double rB, double mA}) tri3 = run(<double>[0, 2, l],
          (KModel m, List<int> n) {
        m.addUdl(0, 0, 2, 0, -w);
        m.addUdl(1, 0, l - 2, -w, 0);
      });
      final ({double rB, double mA}) partial = run(<double>[0, pa, pb, l],
          (KModel m, List<int> n) => m.addUdl(1, 0, pb - pa, -w));
      final ({double rB, double mA}) moment =
          run(<double>[0, a, l], (KModel m, List<int> n) => m.addLoad(n[1], mz: m0));

      _checkAll(c, <String, double?>{
        'point_R_B_support_force': point.rB,
        'point_M_A_internal': point.mA,
        'udl_R_B_support_force': udl.rB,
        'udl_M_A_internal': udl.mA,
        'tri_R_B_support_force': tri.rB,
        'tri_M_A_internal': tri.mA,
        'tri2_R_B_support_force': tri2.rB,
        'tri2_M_A_internal': tri2.mA,
        'tri3_R_B_support_force': tri3.rB,
        'tri3_M_A_internal': tri3.mA,
        'partial_R_B_support_force': partial.rB,
        'partial_M_A_internal': partial.mA,
        'moment_R_B_support_force': moment.rB,
        'moment_M_A_internal': moment.mA,
        'moment_M_A_reaction': -moment.mA,
        'integral_point_R_B': point.rB,
        'integral_udl_R_B': udl.rB,
        'integral_tri_R_B': tri.rB,
        'integral_partial_R_B': partial.rB,
        'integral_moment_R_B': moment.rB,
        'integral_tri2_R_B': tri2.rB,
      });
    });
  });

  group('trusses', () {
    ({KModel model, List<int> nodes}) truss(
      List<(double, double)> points,
      List<(int, int)> bars,
      Map<int, (bool, bool)> supports,
      double ea,
      List<(int, double, double)> loads,
    ) {
      final KModel m = KModel();
      final List<int> idx = <int>[];
      for (int i = 0; i < points.length; i++) {
        final (bool, bool)? s = supports[i];
        idx.add(m.addNode(points[i].$1, points[i].$2,
            fixX: s?.$1 ?? false, fixY: s?.$2 ?? false, fixR: true));
      }
      for (final (int, int) b in bars) {
        m.addMember(idx[b.$1], idx[b.$2], 3e7, ea / 3e7, 1,
            releaseI: true, releaseJ: true);
      }
      for (final (int, double, double) l in loads) {
        m.addLoad(idx[l.$1], fx: l.$2, fy: l.$3);
      }
      return (model: m, nodes: idx);
    }

    test('C08 four-panel Pratt truss', () {
      final Map<String, dynamic> c = _case(ref, 'C08');
      final double p = _input(c, 'panel_m'), h = _input(c, 'height_m');
      final double ea = _input(c, 'A_m2') * _input(c, 'E_kN_m2');
      final List<(double, double)> pts = <(double, double)>[
        (0, 0), (p, 0), (2 * p, 0), (3 * p, 0), (4 * p, 0), (p, h), (2 * p, h), (3 * p, h),
      ];
      final List<(int, int)> bars = <(int, int)>[
        (0, 1), (1, 2), (2, 3), (3, 4), (5, 6), (6, 7), (1, 5), (2, 6), (3, 7),
        (0, 5), (5, 2), (2, 7), (7, 4),
      ];
      final ({KModel model, List<int> nodes}) b = truss(
          pts, bars, <int, (bool, bool)>{0: (true, true), 4: (false, true)}, ea,
          <(int, double, double)>[(2, 0, -_input(c, 'P_kN'))]);
      final KResult r = solveKernel(b.model);
      double n(int mi) => -r.members[mi].endForces[0];
      _checkAll(c, <String, double?>{
        'R_Ay': r.reaction(b.nodes[0], 1),
        'R_Ey': r.reaction(b.nodes[4], 1),
        'N_B1B2': n(0),
        'N_B2B3': n(1),
        'N_T1T2': n(4),
        'N_T2T3': n(5),
        'N_vertical_B2T1': n(7),
        'N_D1_B1T1': n(9),
        'N_D2_T1B3': n(10),
        'N_D4_T3B5': n(12),
        'delta_crown_y': r.displacement(b.nodes[2], 1),
        'delta_support_E_x': r.displacement(b.nodes[4], 0),
      });
    });

    test('C09 cross-braced panel', () {
      final Map<String, dynamic> c = _case(ref, 'C09');
      final double p = _input(c, 'panel_m');
      final double ea = _input(c, 'A_m2') * _input(c, 'E_kN_m2');
      final ({KModel model, List<int> nodes}) b = truss(
        <(double, double)>[(0, 0), (p, 0), (p, p), (0, p)],
        <(int, int)>[(0, 1), (1, 2), (2, 3), (3, 0), (0, 2), (1, 3)],
        <int, (bool, bool)>{0: (true, true), 1: (false, true)},
        ea,
        <(int, double, double)>[(1, _input(c, 'P_kN'), 0)],
      );
      final KResult r = solveKernel(b.model);
      double n(int mi) => -r.members[mi].endForces[0];
      _checkAll(c, <String, double?>{
        'R_Ax': r.reaction(b.nodes[0], 0),
        'R_Ay': r.reaction(b.nodes[0], 1),
        'R_By': r.reaction(b.nodes[1], 1),
        'N_AB': n(0),
        'N_BC': n(1),
        'N_CD': n(2),
        'N_DA': n(3),
        'N_AC': n(4),
        'N_BD': n(5),
        'delta_B_x': r.displacement(b.nodes[1], 0),
        'delta_C_x': r.displacement(b.nodes[2], 0),
        'delta_C_y': r.displacement(b.nodes[2], 1),
      });
    });

    test('C19 three-node truss', () {
      final Map<String, dynamic> c = _case(ref, 'C19');
      final double span = _input(c, 'span_m'), h = _input(c, 'height_m');
      final double ea = _input(c, 'A_m2') * _input(c, 'E_kN_m2');
      final ({KModel model, List<int> nodes}) b = truss(
        <(double, double)>[(0, 0), (span, 0), (span / 2, h)],
        <(int, int)>[(0, 2), (2, 1), (0, 1)],
        <int, (bool, bool)>{0: (true, true), 1: (false, true)},
        ea,
        <(int, double, double)>[(2, 0, -_input(c, 'P_kN'))],
      );
      final KResult r = solveKernel(b.model);
      _checkAll(c, <String, double?>{
        'R_Ay': r.reaction(b.nodes[0], 1),
        'R_By': r.reaction(b.nodes[1], 1),
        'R_Ax': r.reaction(b.nodes[0], 0),
        'N_diagonal': -r.members[0].endForces[0],
        'N_bottom_chord': -r.members[2].endForces[0],
        'member_length_diagonal': r.members[0].length,
        'member_length_bottom': r.members[2].length,
        'delta_crown_y': r.displacement(b.nodes[2], 1),
        'delta_crown_x': r.displacement(b.nodes[2], 0),
        'delta_support_B_x': r.displacement(b.nodes[1], 0),
        'stiff_N_diagonal': -r.members[0].endForces[0],
        'stiff_N_bottom_chord': -r.members[2].endForces[0],
        'stiff_delta_crown_y': r.displacement(b.nodes[2], 1),
        'stiff_delta_crown_x': r.displacement(b.nodes[2], 0),
      });
    });
  });

  group('frames', () {
    ({KModel model, Map<String, int> nodes, List<int> members}) portal(
        Map<String, dynamic> c, bool fixedBases, bool gravity, bool lateral) {
      final double h = _input(c, 'h_m'), l = _input(c, 'L_m');
      final double e = _input(c, 'E_kN_m2'), a = _input(c, 'A_m2');
      final double iz = _input(c, 'I_m4');
      final KModel m = KModel();
      final int na = m.addNode(0, 0, fixX: true, fixY: true, fixR: fixedBases);
      final int nb = m.addNode(0, h);
      final int nm = m.addNode(l / 2, h);
      final int nc = m.addNode(l, h);
      final int nd = m.addNode(l, 0, fixX: true, fixY: true, fixR: fixedBases);
      final List<int> mem = <int>[
        m.addMember(na, nb, e, a, iz),
        m.addMember(nb, nm, e, a, iz),
        m.addMember(nm, nc, e, a, iz),
        m.addMember(nc, nd, e, a, iz),
      ];
      if (gravity) {
        m.addUdl(mem[1], 0, l / 2, -_input(c, 'w_kN_m'));
        m.addUdl(mem[2], 0, l / 2, -_input(c, 'w_kN_m'));
      }
      if (lateral) m.addLoad(nb, fx: _input(c, 'H_kN'));
      return (
        model: m,
        nodes: <String, int>{'a': na, 'b': nb, 'mid': nm, 'c': nc, 'd': nd},
        members: mem,
      );
    }

    test('C10 portal frame, pinned bases', () {
      final Map<String, dynamic> c = _case(ref, 'C10');
      final double h = _input(c, 'h_m'), l = _input(c, 'L_m');
      final ({KModel model, Map<String, int> nodes, List<int> members}) g =
          portal(c, false, true, false);
      final ({KModel model, Map<String, int> nodes, List<int> members}) la =
          portal(c, false, false, true);
      final ({KModel model, Map<String, int> nodes, List<int> members}) cb =
          portal(c, false, true, true);
      final KResult rg = solveKernel(g.model);
      final KResult rl = solveKernel(la.model);
      final KResult rc = solveKernel(cb.model);
      // the closed forms the reference states, from its own slope-deflection
      // equations: k = EI/L, c = EI/h, no axial deformation assumed
      final double w = _input(c, 'w_kN_m');
      final double bigH = _input(c, 'H_kN');
      final double ei = _input(c, 'E_kN_m2') * _input(c, 'I_m4');
      final double kBeam = ei / l, cCol = ei / h;
      final double gravityEnd = -(w * l * l / 12) * 3 * l / (3 * l + 2 * h);
      final double lateralSway =
          bigH * h * h * (1 / (12 * kBeam) + 1 / (6 * cCol));
      _checkAll(c, <String, double?>{
        'gravity_M_beam_end': sectionForces(rg, g.members[1], 0)[2],
        'gravity_M_beam_end_closed_form': gravityEnd,
        'lateral_M_col_top_closed_form': bigH * h / 2,
        'lateral_sway_closed_form': lateralSway,
        'gravity_M_midspan': sectionForces(rg, g.members[1], l / 2)[2],
        'gravity_R_Ay': rg.reaction(g.nodes['a']!, 1),
        'gravity_R_Ax': rg.reaction(g.nodes['a']!, 0),
        'gravity_delta_midspan': rg.displacement(g.nodes['mid']!, 1),
        'lateral_M_col_top': sectionForces(rl, la.members[0], h)[2],
        'lateral_sway': rl.displacement(la.nodes['b']!, 0),
        'lateral_R_Dy': rl.reaction(la.nodes['d']!, 1),
        'combined_R_Ax': rc.reaction(cb.nodes['a']!, 0),
        'combined_R_Ay': rc.reaction(cb.nodes['a']!, 1),
        'combined_R_Dy': rc.reaction(cb.nodes['d']!, 1),
      });
    });

    test('C11 portal frame, fixed bases', () {
      final Map<String, dynamic> c = _case(ref, 'C11');
      final double h = _input(c, 'h_m'), l = _input(c, 'L_m');
      final ({KModel model, Map<String, int> nodes, List<int> members}) g =
          portal(c, true, true, false);
      final ({KModel model, Map<String, int> nodes, List<int> members}) la =
          portal(c, true, false, true);
      final ({KModel model, Map<String, int> nodes, List<int> members}) cb =
          portal(c, true, true, true);
      final KResult rg = solveKernel(g.model);
      final KResult rl = solveKernel(la.model);
      final KResult rc = solveKernel(cb.model);
      // fixed bases: M = -(w L^2/12) * 4L/(4L + 2h); the base moment is half of
      // it, the other way. Lateral: (4c + 6k) theta = 6c psi and
      // 6c (theta - 2 psi) = -H h / 2, so psi = H h / (15 c) and
      // M_base = 2c (theta - 3 psi) with theta = 0.75 psi.
      final double w = _input(c, 'w_kN_m');
      final double bigH = _input(c, 'H_kN');
      final double ei = _input(c, 'E_kN_m2') * _input(c, 'I_m4');
      final double cCol = ei / h;
      final double gravityEnd = -(w * l * l / 12) * 4 * l / (4 * l + 2 * h);
      final double psi = bigH * h / (15 * cCol);
      _checkAll(c, <String, double?>{
        'gravity_M_beam_end': sectionForces(rg, g.members[1], 0)[2],
        'gravity_M_beam_end_closed_form': gravityEnd,
        'gravity_M_col_base_closed_form': -gravityEnd / 2,
        'lateral_M_col_base_closed_form': 2 * cCol * (0.75 * psi - 3 * psi),
        'lateral_sway_closed_form': psi * h,
        'gravity_M_col_base': sectionForces(rg, g.members[0], 0)[2],
        'gravity_M_midspan': sectionForces(rg, g.members[1], l / 2)[2],
        'gravity_delta_midspan': rg.displacement(g.nodes['mid']!, 1),
        'lateral_M_col_base': sectionForces(rl, la.members[0], 0)[2],
        'lateral_M_col_top': sectionForces(rl, la.members[0], h)[2],
        'lateral_sway': rl.displacement(la.nodes['b']!, 0),
        'combined_R_Ax': rc.reaction(cb.nodes['a']!, 0),
        'combined_R_Ay': rc.reaction(cb.nodes['a']!, 1),
      });
    });

    test('C16 two-storey single-bay frame', () {
      final Map<String, dynamic> c = _case(ref, 'C16');
      final double h = _input(c, 'h_m'), l = _input(c, 'L_m');
      final double w = _input(c, 'w_kN_m');
      final double e = 3.0e7, a = _input(c, 'EA_kN') / 3.0e7, iz = 1e-3;
      final KModel m = KModel();
      final int na = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
      final int nb = m.addNode(0, h);
      final int nc = m.addNode(l, h);
      final int nd = m.addNode(l, 0, fixX: true, fixY: true, fixR: true);
      final int ne = m.addNode(0, 2 * h);
      final int nf = m.addNode(l, 2 * h);
      final int ab = m.addMember(na, nb, e, a, iz);
      final int bc = m.addMember(nb, nc, e, a, iz);
      final int dc = m.addMember(nd, nc, e, a, iz);
      m.addMember(nb, ne, e, a, iz);
      final int ef = m.addMember(ne, nf, e, a, iz);
      m.addMember(nf, nc, e, a, iz);
      m.addUdl(bc, 0, l, -w);
      m.addUdl(ef, 0, l, -w);
      m.addLoad(nb, fx: _input(c, 'H1_kN'));
      m.addLoad(ne, fx: _input(c, 'H2_kN'));
      final KResult r = solveKernel(m);
      _checkAll(c, <String, double?>{
        'R_Ax': r.reaction(na, 0),
        'R_Ay': r.reaction(na, 1),
        'R_Az': r.reaction(na, 2),
        'R_Dx': r.reaction(nd, 0),
        'R_Dy': r.reaction(nd, 1),
        'R_Dz': r.reaction(nd, 2),
        'drift_1st': r.displacement(nb, 0),
        'drift_2nd': r.displacement(ne, 0) - r.displacement(nb, 0),
        'M_colAB_base': sectionForces(r, ab, 0)[2],
        'M_colAB_top': sectionForces(r, ab, h)[2],
        'M_beamBC_left': sectionForces(r, bc, 0)[2],
        'M_beamBC_right': sectionForces(r, bc, l)[2],
        'M_colDC_base': sectionForces(r, dc, 0)[2],
        'M_beamEF_right': sectionForces(r, ef, l)[2],
      });
    });
    // A node is the one thing that, if it went wrong, would make every number
    // after it wrong without showing. The 222 quantities check the numbers a
    // case asks for; they do not check that the joint itself is in balance.
    // These guards carry both ends of a node as numbers and check the balance.
    test('C11, fixed bases: every node balances in force and in moment', () {
      final Map<String, dynamic> c = _case(ref, 'C11');
      final ({KModel model, Map<String, int> nodes, List<int> members}) g =
          portal(c, true, true, true);
      final KResult r = solveKernel(g.model);
      _checkNodes(r, 'C11 fixed, gravity and lateral');
    });

    test('C10, pinned bases: every node balances, and a free rotation carries '
        'no moment', () {
      final Map<String, dynamic> c = _case(ref, 'C10');
      final ({KModel model, Map<String, int> nodes, List<int> members}) g =
          portal(c, false, true, true);
      final KResult r = solveKernel(g.model);
      _checkNodes(r, 'C10 pinned, gravity and lateral');
      // A pinned base: the rotation is free, so the support holds no moment and
      // the joint carries none. If the two ends did not cancel, this line would
      // be the one that says so.
      final int a = g.nodes['a']!;
      final ({double fx, double fy, double m}) gap = _nodeGap(r, a);
      expect(r.reaction(a, 2).abs() < 1e-9, isTrue,
          reason: 'a pinned base holds no moment: reaction '
              '${r.reaction(a, 2)}');
      expect(gap.m.abs() < 1e-6, isTrue,
          reason: 'C10 node $a M: the joint carries no moment, gap ${gap.m}. '
              'Ends: ${_endsAtNode(r, a).ends.join(' | ')}');
    });

    test('C11 node b: both ends of the joint as numbers, and their sum', () {
      final Map<String, dynamic> c = _case(ref, 'C11');
      final double h = _input(c, 'h_m'), l = _input(c, 'L_m');
      final ({KModel model, Map<String, int> nodes, List<int> members}) g =
          portal(c, true, true, true);
      final KResult r = solveKernel(g.model);
      final int b = g.nodes['b']!;
      final ({double fx, double fy, double m, List<String> ends}) at =
          _endsAtNode(r, b);
      // Node b is the top of column a-b and the left end of beam b-mid: the two
      // members the joint is made of, each with its own end force.
      expect(at.ends.length, 2,
          reason: 'node b joins the column and the beam: ${at.ends}');
      final ({double fx, double fy, double m}) ap = _appliedAt(r.model, b);
      // The lateral load sits on this node, so the moment line is the joint's
      // own continuity and the force lines carry H.
      expect((at.m - ap.m - r.reaction(b, 2)).abs() < 1e-6, isTrue,
          reason: 'C11 node b: the two ends of the joint do not cancel. '
              'Ends: ${at.ends.join(' | ')} | applied M ${ap.m}, reaction '
              '${r.reaction(b, 2)}');
      expect((at.fx - ap.fx - r.reaction(b, 0)).abs() < 1e-6, isTrue,
          reason: 'C11 node b Fx: ${at.ends.join(' | ')} | applied ${ap.fx}, '
              'reaction ${r.reaction(b, 0)}');
      // The numbers the two ends carry, printed: the sum is the check, and a
      // reader can add them up himself.
      expect(at.m.abs() < 1e-6, isTrue,
          reason: 'C11 node b: M from member ends sums to ${at.m}. '
              'Ends: ${at.ends.join(' | ')} (h $h, L $l)');
    });

    test('the guard is a guard: a moment shifted by 1 kNm is caught', () {
      final Map<String, dynamic> c = _case(ref, 'C11');
      final ({KModel model, Map<String, int> nodes, List<int> members}) g =
          portal(c, true, true, true);
      final KResult r = solveKernel(g.model);
      final int b = g.nodes['b']!;
      // The same solve, with one member's end moment moved by 1 kNm. A guard
      // that cannot fail is not a guard: this proves the number above is a
      // measurement, not a statement about numbers that are zero by shape.
      final List<KMemberState> tweaked = <KMemberState>[
        for (final KMemberState st in r.members) st,
      ];
      final KMemberState first = r.members[g.members[0]];
      tweaked[g.members[0]] = KMemberState(
        first.member,
        first.length,
        first.c,
        first.s,
        // Index 5 is the moment at the j end, which is the end at node b: the
        // shift has to land on the node the gap is measured at, or the test
        // would be checking a node nobody touched.
        <double>[...first.endForces]..[5] += 1.0,
        first.localDisplacements,
        first.iNode,
        first.jNode,
      );
      final KResult bad =
          KResult(r.model, r.displacements, r.reactions, tweaked);
      final ({double fx, double fy, double m}) gap = _nodeGap(bad, b);
      expect(gap.m.abs(), closeTo(1.0, 1e-9),
          reason: 'a 1 kNm shift at one end of node b must show as a 1 kNm gap; '
              'it showed ${gap.m}. Ends: ${_endsAtNode(bad, b).ends.join(' | ')}');
    });
  });

  group('gable frame and influence lines', () {
    test('C12 gable frame, pinned bases', () {
      final Map<String, dynamic> c = _case(ref, 'C12');
      final double l = _input(c, 'span_m'), h = _input(c, 'eave_m');
      final double rise = _input(c, 'ridge_m'), w = _input(c, 'w_kN_m');
      final double e = _input(c, 'E_kN_m2'), a = _input(c, 'A_m2');
      final double iz = _input(c, 'I_m4');

      ({KModel model, Map<String, int> nodes, List<int> members}) build(
          bool gravity, bool lateral) {
        final KModel m = KModel();
        final int na = m.addNode(0, 0, fixX: true, fixY: true);
        final int nb = m.addNode(0, h);
        final int nc = m.addNode(l / 2, rise);
        final int nd = m.addNode(l, h);
        final int ne = m.addNode(l, 0, fixX: true, fixY: true);
        final int ab = m.addMember(na, nb, e, a, iz);
        final int bc = m.addMember(nb, nc, e, a, iz);
        final int cd = m.addMember(nc, nd, e, a, iz);
        final int de = m.addMember(nd, ne, e, a, iz);
        if (gravity) {
          for (final (int, int, int) pair in <(int, int, int)>[
            (bc, nb, nc),
            (cd, nc, nd),
          ]) {
            final double x0 = m.nodes[pair.$2].x, y0 = m.nodes[pair.$2].y;
            final double x1 = m.nodes[pair.$3].x, y1 = m.nodes[pair.$3].y;
            final double lm = math.sqrt(math.pow(x1 - x0, 2) + math.pow(y1 - y0, 2));
            final double ca = (x1 - x0) / lm, sa = (y1 - y0) / lm;
            // w is per unit horizontal length: on the member axis that is
            // w*cos(a) per unit member length, so the transverse part is
            // -w*cos^2 and the axial part -w*sin*cos
            m.addUdl(pair.$1, 0, lm, -w * ca * ca);
            final double wa = -w * sa * ca;
            m.addLoad(pair.$2, fx: wa * lm / 2 * ca, fy: wa * lm / 2 * sa);
            m.addLoad(pair.$3, fx: wa * lm / 2 * ca, fy: wa * lm / 2 * sa);
          }
        }
        if (lateral) m.addLoad(nb, fx: _input(c, 'H_kN'));
        return (
          model: m,
          nodes: <String, int>{'a': na, 'b': nb, 'c': nc, 'd': nd, 'e': ne},
          members: <int>[ab, bc, cd, de],
        );
      }

      final ({KModel model, Map<String, int> nodes, List<int> members}) g =
          build(true, false);
      final ({KModel model, Map<String, int> nodes, List<int> members}) la =
          build(false, true);
      final ({KModel model, Map<String, int> nodes, List<int> members}) cb =
          build(true, true);
      final KResult rg = solveKernel(g.model);
      final KResult rl = solveKernel(la.model);
      final KResult rc = solveKernel(cb.model);
      _checkAll(c, <String, double?>{
        'gravity_M_rafter_at_B': sectionForces(rg, g.members[1], 0)[2],
        'gravity_M_ridge':
            sectionForces(rg, g.members[1], rg.members[g.members[1]].length)[2],
        'gravity_R_Ax': rg.reaction(g.nodes['a']!, 0),
        'gravity_R_Ay': rg.reaction(g.nodes['a']!, 1),
        'gravity_ux_B': rg.displacement(g.nodes['b']!, 0),
        'gravity_uy_ridge': rg.displacement(g.nodes['c']!, 1),
        'lateral_M_col_top': sectionForces(rl, la.members[0], h)[2],
        'lateral_ux_B': rl.displacement(la.nodes['b']!, 0),
        'combined_R_Ax': rc.reaction(cb.nodes['a']!, 0),
        'combined_R_Ay': rc.reaction(cb.nodes['a']!, 1),
        'combined_R_Ex': rc.reaction(cb.nodes['e']!, 0),
        'combined_R_Ey': rc.reaction(cb.nodes['e']!, 1),
        'combined_M_rafter_CD_at_D':
            sectionForces(rc, cb.members[2], rc.members[cb.members[2]].length)[2],
      });
    });
  });

  group('influence lines', () {
    test('C17 two-span continuous beam, moving unit load', () {
      final Map<String, dynamic> c = _case(ref, 'C17');
      final double l = _input(c, 'L_m');
      final double pMoving = _input(c, 'P_moving_kN');
      final double wCheck = _input(c, 'w_check_kN_m');
      const double ei = 30000.0;

      // the middle support node, read from the model rather than assumed
      int indexAt(KResult r, double x) {
        for (int i = 0; i < r.model.nodes.length; i++) {
          if ((r.model.nodes[i].x - x).abs() < 1e-9) return i;
        }
        throw StiffnessReject('R06', 'no node at x = $x');
      }

      ({KResult result, List<int> nodes}) at(double z) {
        requireInDomain('a moving load on the two-span beam', z, 0, 2 * l);
        final Set<double> set = <double>{0, l, 2 * l, z};
        final List<double> stations = set.toList()..sort();
        final ({KModel model, List<int> nodes}) b = _beam(
            stations,
            <double, Support>{0: _pin, l: _roller, 2 * l: _roller},
            ei: ei);
        int zi = -1;
        for (int i = 0; i < b.model.nodes.length; i++) {
          if ((b.model.nodes[i].x - z).abs() < 1e-9) zi = i;
        }
        expect(zi, isNonNegative, reason: 'the load station z = $z is a node');
        b.model.addLoad(b.nodes[zi], fy: -1);
        return (result: solveKernel(b.model), nodes: b.nodes);
      }

      Map<String, double> read(double z) {
        final ({KResult result, List<int> nodes}) s = at(z);
        final KResult r = s.result;
        double local(int mi, double xg) =>
            xg - r.model.nodes[r.members[mi].iNode].x;
        final int mb = r.memberAtGlobalX(l);
        final int m3 = r.memberAtGlobalX(3.0);
        final int m15 = r.memberAtGlobalX(1.5);
        return <String, double>{
          'RA': r.reaction(s.nodes.first, 1),
          'RB': r.reaction(s.nodes[indexAt(r, l)], 1),
          'RC': r.reaction(s.nodes.last, 1),
          'MB': sectionForces(r, mb, local(mb, l))[2],
          'M3': sectionForces(r, m3, local(m3, 3.0))[2],
          'V3': sectionForces(r, m15, local(m15, 1.5))[1],
        };
      }

      ({double value, double station}) cubicExtreme(
          double Function(double) f, double lo, double hi) {
        final double step = (hi - lo) / 3;
        final List<double> xs = <double>[lo, lo + step, lo + 2 * step, hi];
        final List<double> ys = <double>[for (final double x in xs) f(x)];
        final List<double> co = List<double>.filled(4, 0);
        for (int i = 0; i < 4; i++) {
          List<double> basis = <double>[1];
          double denom = 1;
          for (int j = 0; j < 4; j++) {
            if (i == j) continue;
            final List<double> next = List<double>.filled(basis.length + 1, 0);
            for (int k = 0; k < basis.length; k++) {
              next[k] += -xs[j] * basis[k];
              next[k + 1] += basis[k];
            }
            basis = next;
            denom *= (xs[i] - xs[j]);
          }
          for (int k = 0; k < 4; k++) {
            co[k] += ys[i] * basis[k] / denom;
          }
        }
        final double qa = 3 * co[3], qb = 2 * co[2], qc = co[1];
        final List<double> roots = <double>[];
        if (qa.abs() < 1e-13) {
          if (qb.abs() > 1e-13) roots.add(-qc / qb);
        } else {
          final double disc = qb * qb - 4 * qa * qc;
          if (disc >= 0) {
            final double sq = math.sqrt(disc);
            roots.add((-qb + sq) / (2 * qa));
            roots.add((-qb - sq) / (2 * qa));
          }
        }
        ({double value, double station})? best;
        for (final double x in roots) {
          if (x < lo - 1e-9 || x > hi + 1e-9) continue;
          double v = 0;
          for (int k = 0; k < 4; k++) {
            v += co[k] * math.pow(x, k);
          }
          if (best == null || v < best.value) {
            best = (value: v, station: x);
          }
        }
        return best ?? (value: f(lo), station: lo);
      }

      double extreme(
          double Function(double) f, double sign, List<double> kinks) {
        const int n = 24;
        final Set<double> set = <double>{
          for (int i = 0; i <= n; i++) 2 * l * i / n,
          ...kinks,
        };
        final List<double> xs = set.toList()..sort();
        final List<double> ys = <double>[for (final double x in xs) sign * f(x)];
        int best = 0;
        for (int i = 1; i < ys.length; i++) {
          if (ys[i] > ys[best]) best = i;
        }
        if (kinks.contains(xs[best])) return sign * ys[best];
        final double a0 = xs[math.max(0, best - 1)];
        final double b0 = xs[math.min(xs.length - 1, best + 1)];
        for (final double k in kinks) {
          if (k > a0 && k < b0) return sign * ys[best];
        }
        return sign * cubicExtreme((double z) => sign * f(z), a0, b0).value;
      }

      double simpson(double Function(double) f) {
        const int n = 120;
        final double step = 2 * l / n;
        double total = f(0) + f(2 * l);
        for (int i = 1; i < n; i++) {
          total += (i.isOdd ? 4 : 2) * f(i * step);
        }
        return total * step / 3;
      }

      final Map<String, double> a3 = read(3.0);
      final Map<String, double> a15 = read(1.5);
      final ({double value, double station}) mbA =
          cubicExtreme((double z) => read(z)['MB']!, 0, l);
      final ({double value, double station}) mbB =
          cubicExtreme((double z) => read(z)['MB']!, l, 2 * l);
      final ({double value, double station}) mbMin =
          mbA.value <= mbB.value ? mbA : mbB;
      final List<double> kinks = <double>[0, l, 2 * l];
      final double m3max =
          extreme((double z) => read(z)['M3']!, 1, <double>[...kinks, 3.0]);
      final double areaMb = simpson((double z) => read(z)['MB']!);
      final double areaRb = simpson((double z) => read(z)['RB']!);

      _checkAll(c, <String, double?>{
        'IL_RA_z3': a3['RA'],
        'IL_RB_z3': a3['RB'],
        'IL_RC_z3': a3['RC'],
        'IL_MB_z3': a3['MB'],
        'IL_M3_z3': a3['M3'],
        // the unit load sits at the section, so the shear jumps by 1 there
        'IL_V3_z1.5': a15['V3']! - 1,
        'IL_MB_min': mbMin.value,
        'IL_MB_min_at_z': mbMin.station,
        'IL_RA_min': extreme((double z) => read(z)['RA']!, -1, kinks),
        'IL_RC_min': extreme((double z) => read(z)['RC']!, -1, kinks),
        'IL_RB_max': extreme((double z) => read(z)['RB']!, 1, kinks),
        'IL_M3_max': m3max,
        'area_IL_MB': areaMb,
        'area_IL_RB': areaRb,
        'udl_MB_from_IL': areaMb * wCheck,
        'udl_RB_from_IL': areaRb * wCheck,
        'moving_P100_M3_max': pMoving * m3max,
        'moving_P100_MB_hog': pMoving * mbMin.value,
        'stiff_IL_RA_z3': a3['RA'],
        'stiff_IL_RB_z3': a3['RB'],
        'stiff_IL_MB_z3': a3['MB'],
      });
    });
  });

  group('arches', () {
    test('C13 three-hinged parabolic arch', () {
      final Map<String, dynamic> c = _case(ref, 'C13');
      final ParabolicArch a = ParabolicArch(
        span: _input(c, 'L_m'),
        rise: _input(c, 'rise_m'),
        ei: _input(c, 'EI_kNm2'),
        ea: _input(c, 'EA_kN'),
        p: _input(c, 'P_kN'),
      );
      final double h = a.threeHingedThrust;
      _checkAll(c, <String, double?>{
        'H': h,
        'V_A': a.p / 2,
        'V_E': a.p / 2,
        'M_at_x_2.5': a.momentAt(2.5, h),
        'M_at_x_5': a.momentAt(5, h),
        'M_at_crown_internal': a.momentAt(a.halfSpan, h),
        'N_at_springing': a.axialAt(0, h),
        'N_at_crown': a.axialAt(a.halfSpan, h),
        'delta_crown': a.threeHingedCrownDeflection(),
      });
    });

    test('C14 two-hinged parabolic arch', () {
      final Map<String, dynamic> c = _case(ref, 'C14');
      final ParabolicArch a = ParabolicArch(
        span: _input(c, 'L_m'),
        rise: _input(c, 'rise_m'),
        ei: _input(c, 'EI_kNm2'),
        ea: _input(c, 'EA_kN'),
        p: _input(c, 'P_kN'),
      );
      final double h = a.twoHingedThrust;
      _checkAll(c, <String, double?>{
        'H': h,
        'V_A': a.p / 2,
        'M_at_x_2.5': a.momentAt(2.5, h),
        'M_at_x_5': a.momentAt(5, h),
        'M_at_crown_internal': a.momentAt(a.halfSpan, h),
        'N_at_springing': a.axialAt(0, h),
        'N_at_crown': a.axialAt(a.halfSpan, h),
        'delta_crown': a.twoHingedCrownDeflection(),
      });
    });
  });

  group('the inputs the engine must refuse', () {
    test('R02 a zero-length member', () {
      final KModel m = KModel();
      final int a = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
      final int b = m.addNode(0, 0);
      m.addMember(a, b, 3e7, 0.09, 1e-3);
      expect(
          () => solveKernel(m),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R02')));
    });

    test('R12 an explicit EI = 0 on a member that bends', () {
      final KModel m = KModel();
      final int a = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
      final int b = m.addNode(6, 0, fixY: true);
      m.addMember(a, b, 3e7, 0.09, 0);
      expect(
          () => solveKernel(m),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R12')));
    });

    test('R13 a transverse load on a member hinged at both ends', () {
      final KModel m = KModel();
      final int a = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
      final int b = m.addNode(3, 0, fixR: true);
      final int c = m.addNode(6, 0, fixY: true, fixR: true);
      m.addMember(a, b, 3e7, 0.002, 1, releaseI: true, releaseJ: true);
      m.addMember(b, c, 3e7, 0.002, 1, releaseI: true, releaseJ: true);
      m.addUdl(0, 0, 3, -5);
      expect(
          () => solveKernel(m),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R13')));
    });

    test('R01 the same member entered twice', () {
      final KModel m = KModel();
      final int a = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
      final int b = m.addNode(6, 0, fixY: true);
      m.addMember(a, b, 3e7, 0.09, 1e-3);
      m.addMember(a, b, 3e7, 0.09, 1e-3);
      expect(
          () => solveKernel(m),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R01')));
    });

    test('R03 a mechanism: a beam on one support', () {
      final KModel m = KModel();
      final int a = m.addNode(0, 0, fixX: true, fixY: true);
      final int b = m.addNode(6, 0);
      m.addMember(a, b, 3e7, 0.09, 1e-3);
      m.addLoad(b, fy: -10);
      expect(
          () => solveKernel(m),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R03')));
    });

    test('R04 a rotation with no stiffness: every member end there is released',
        () {
      final KModel m = KModel();
      final int a = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
      final int b = m.addNode(3, 0, fixY: true);
      final int c = m.addNode(6, 0, fixX: true, fixY: true, fixR: true);
      m.addMember(a, b, 3e7, 0.09, 1e-3, releaseJ: true);
      m.addMember(b, c, 3e7, 0.09, 1e-3, releaseI: true);
      expect(
          () => solveKernel(m),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R04')));
    });

    test('R05 a couple at a pinned end', () {
      final KModel m = KModel();
      final int a = m.addNode(0, 0, fixX: true, fixY: true);
      final int b = m.addNode(6, 0, fixY: true);
      m.addMember(a, b, 3e7, 0.09, 1e-3);
      m.addLoad(a, mz: 40);
      expect(
          () => solveKernel(m),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R05')));
    });

    test('R07 two supports at one point', () {
      final KModel m = KModel();
      final int a = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
      final int b = m.addNode(0, 0, fixY: true);
      final int c = m.addNode(6, 0, fixY: true);
      m.addMember(a, c, 3e7, 0.09, 1e-3);
      m.addMember(b, c, 3e7, 0.09, 1e-3);
      expect(
          () => solveKernel(m),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R07')));
    });

    test('R08 a three-hinged arch with zero rise', () {
      expect(
          () => ParabolicArch(span: 20, rise: 0, ei: 150000, ea: 3600000, p: 100),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R08')));
    });

    test('R11 a moving load beyond the end of the beam', () {
      expect(
          () => requireInDomain('a moving load', 13, 0, 12),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R11')));
    });

    test('R09 a member with A = 0', () {
      final KModel m = KModel();
      final int a = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
      final int b = m.addNode(6, 0, fixY: true);
      m.addMember(a, b, 3e7, 0, 1e-3);
      expect(
          () => solveKernel(m),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R09')));
    });

    test('R10 a negative second moment of area', () {
      final KModel m = KModel();
      final int a = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
      final int b = m.addNode(6, 0, fixY: true);
      m.addMember(a, b, 3e7, 0.09, -1e-3);
      expect(
          () => solveKernel(m),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R10')));
    });

    test('R06 a station outside the member it names', () {
      final KModel m = KModel();
      final int a = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
      final int b = m.addNode(6, 0, fixY: true);
      m.addMember(a, b, 3e7, 0.09, 1e-3);
      final KResult r = solveKernel(m);
      expect(
          () => sectionForces(r, 0, 7),
          throwsA(isA<StiffnessReject>()
              .having((StiffnessReject e) => e.code, 'code', 'R06')));
    });
  });
}
