// Two guards the reference file cannot hold on its own.
//
// The reference gives one side of a joint, so it cannot ask whether the two
// sides balance. These tests ask it against arithmetic that can be done by hand
// and written down before the kernel runs:
//
//   a beam fixed at both ends, uniform load  -> end moment = w L^2 / 12
//   a beam fixed at both ends, load at midspan -> end moment = P L / 8
//
// and then, on a frame the kernel solves:
//
//   at a joint, the member end moments sum to zero
//   at a joint between two collinear members, the internal moment is continuous
//
// The point of the first pair is that the number on the right is not the
// kernel's own: it is the formula, written beside the comparison, so a test
// that passed by agreeing with itself could not pass this one.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/stiffness_kernel.dart';

/// A beam fixed at both ends. A point load puts a node at midspan.
({KResult result, List<int> nodes}) fixedEnded({
  double l = 6.0,
  double ei = 30000.0,
  double? udl,
  double? point,
}) {
  final KModel m = KModel();
  final List<double> stations = <double>[0, if (point != null) l / 2, l];
  final List<int> idx = <int>[];
  for (final double x in stations) {
    final bool fixed = x == 0 || x == l;
    // fixY is the support, and only the two ends are supports: a midspan node
    // put on a support takes the whole point load and the ends carry nothing,
    // which is what this test was reading as a zero end moment.
    idx.add(m.addNode(x, 0, fixX: fixed, fixY: fixed, fixR: fixed));
  }
  for (int i = 0; i + 1 < stations.length; i++) {
    m.addMember(idx[i], idx[i + 1], 3.0e7, 0.09, ei / 3.0e7);
  }
  if (udl != null) {
    for (int i = 0; i + 1 < stations.length; i++) {
      m.addUdl(i, 0, stations[i + 1] - stations[i], -udl);
    }
  }
  if (point != null) m.addLoad(idx[1], fy: -point);
  return (result: solveKernel(m), nodes: idx);
}

void main() {
  test('fixed-ended beam under a uniform load: the end moment is w L^2 / 12',
      () {
    const double w = 10.0, l = 6.0;
    final ({KResult result, List<int> nodes}) b = fixedEnded(l: l, udl: w);
    final KResult r = b.result;
    final int last = r.members.length - 1;
    // the formula, and it is not the kernel's number:
    final double theory = -w * l * l / 12; // -30.000000
    expect(theory, closeTo(-30.0, 1e-12));
    expect(sectionForces(r, 0, 0)[2], closeTo(theory, 1e-9),
        reason: 'left end: -w L^2 / 12');
    expect(sectionForces(r, last, r.members[last].length)[2], closeTo(theory, 1e-9),
        reason: 'right end: -w L^2 / 12');
  });

  test('fixed-ended beam with the load at midspan: the end moment is P L / 8',
      () {
    const double p = 20.0, l = 6.0;
    final ({KResult result, List<int> nodes}) b = fixedEnded(l: l, point: p);
    final KResult r = b.result;
    final int last = r.members.length - 1;
    // the formula, and it is not the kernel's number:
    final double theory = -p * l / 8; // -15.000000
    expect(theory, closeTo(-15.0, 1e-12));
    expect(sectionForces(r, 0, 0)[2], closeTo(theory, 1e-9),
        reason: 'left end: -P L / 8');
    expect(sectionForces(r, last, r.members[last].length)[2], closeTo(theory, 1e-9),
        reason: 'right end: -P L / 8');
  });

  test('at a joint, the member end moments sum to zero', () {
    // the two-storey frame of C16, whose joints carry no applied moment
    const double h = 3.5, l = 6.0, w = 12.0;
    const double e = 3.0e7, iz = 1e-3;
    const double a = 2.7e6 / 3.0e7;
    final KModel m = KModel();
    final int na = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
    final int nb = m.addNode(0, h);
    final int nc = m.addNode(l, h);
    final int nd = m.addNode(l, 0, fixX: true, fixY: true, fixR: true);
    final int ne = m.addNode(0, 2 * h);
    final int nf = m.addNode(l, 2 * h);
    m.addMember(na, nb, e, a, iz);
    final int bc = m.addMember(nb, nc, e, a, iz);
    m.addMember(nd, nc, e, a, iz);
    m.addMember(nb, ne, e, a, iz);
    final int ef = m.addMember(ne, nf, e, a, iz);
    m.addMember(nf, nc, e, a, iz);
    m.addUdl(bc, 0, l, -w);
    m.addUdl(ef, 0, l, -w);
    m.addLoad(nb, fx: 20);
    m.addLoad(ne, fx: 15);
    final KResult r = solveKernel(m);

    for (final int node in <int>[nb, nc, ne, nf]) {
      double sum = 0;
      for (int mi = 0; mi < r.members.length; mi++) {
        final KMemberState st = r.members[mi];
        if (st.iNode == node) sum += st.endForces[2];
        if (st.jNode == node) sum += st.endForces[5];
      }
      // a joint with no applied couple: the member end moments cancel. The
      // moment is a scalar about z, so the local end moments need no rotation.
      expect(sum.abs(), lessThan(1e-6),
          reason: 'joint $node: the end moments sum to $sum, not 0');
    }
  });

  test('two collinear members at a joint share one internal moment', () {
    // the top storey of the same frame: the column BE and the beam EF meet at
    // E, and the column FC and the beam EF meet at F. A collinear pair must
    // read the same internal moment; members at an angle read their own local
    // sagging, so they are compared by the end-moment sum above, not here.
    const double l = 6.0;
    final KModel m = KModel();
    final int a = m.addNode(0, 0, fixX: true, fixY: true, fixR: true);
    final int b = m.addNode(0, l);
    final int c = m.addNode(0, 2 * l, fixX: true, fixY: true, fixR: true);
    m.addMember(a, b, 3.0e7, 0.09, 1e-3);
    m.addMember(b, c, 3.0e7, 0.09, 1e-3);
    m.addLoad(b, fx: 10);
    final KResult r = solveKernel(m);
    final double below = sectionForces(r, 0, r.members[0].length)[2];
    final double above = sectionForces(r, 1, 0)[2];
    // one member's j end and the next one's i end are the same section
    expect(below, closeTo(above, 1e-9),
        reason: 'the internal moment must be continuous across a collinear joint: '
            '$below below, $above above');
  });
}
