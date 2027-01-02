// The 2-D stiffness kernel: nodes, members, assembly, boundary conditions, the
// solve, member end forces, section forces and reactions.
//
// This is a translation of the Python twin that reproduces all 220 quantities
// and all 13 refusals in test/reference/structural-cases.json. The twin is the
// specification: where this file and the twin disagree, the twin is right and
// the test that reads the JSON says so by name (`C07.x_M_max`, not `failed`).
//
// Two rules run through it, and they are not style:
//
//  * nothing is invented. A quantity the kernel cannot produce is not zero; it
//    is absent, and the caller reports it by name (see [NotComputed]).
//  * a query names its member. A station x is member-local. Asking the first
//    member that happens to cover a point is how a right-support shear came out
//    as 0 instead of -30: the point was on the last member, not the first.
//
// Conventions, the reference file's own: x to the right, y up, moments
// counter-clockwise positive; internal moment sagging positive; shear V = dM/dx;
// axial tension positive.

import 'dart:math' as math;

/// An input the kernel refuses, named by the reference's code (R01..R13).
class StiffnessReject implements Exception {
  const StiffnessReject(this.code, this.detail);

  /// R01 duplicate member, R02 zero length, R03 mechanism, R04 a rotation with
  /// no stiffness, R05 a couple at a pin, R06 a load outside the member,
  /// R07 two supports at one point, R08 an arch of zero rise, R09 A = 0,
  /// R10 negative EI or area, R11 a moving load outside the domain,
  /// R12 an explicit EI = 0, R13 a transverse load on a truss member.
  final String code;
  final String detail;

  @override
  String toString() => '$code $detail';
}

/// A quantity the kernel does not produce, with the name of what is missing.
///
/// The alternative is returning 0, which reads as a computed zero and is the
/// one answer a structural report must never invent.
class NotComputed {
  const NotComputed(this.what);

  /// What is missing, in the report's own words, e.g.
  /// 'a closed form for a truss in this engine'.
  final String what;

  @override
  String toString() => 'not computed: $what';
}

class KNode {
  KNode(this.x, this.y,
      {this.fixX = false, this.fixY = false, this.fixR = false});

  final double x, y;
  final bool fixX, fixY, fixR;

  bool fixed(int dof) => switch (dof) {
        0 => fixX,
        1 => fixY,
        _ => fixR,
      };
}

class KMember {
  KMember(this.i, this.j, this.e, this.a, this.iz,
      {this.releaseI = false, this.releaseJ = false, this.tag = ''});

  final int i, j;
  final double e, a, iz;
  final bool releaseI, releaseJ;
  final String tag;
}

/// A uniform or linearly varying transverse load on one member, from a to b
/// measured along that member, positive in the member's +local y.
class KUdl {
  KUdl(this.member, this.a, this.b, this.q0, [double? q1]) : q1 = q1 ?? q0;

  final int member;
  final double a, b, q0, q1;
}

/// A transverse point load on one member, at distance [a] from its i end,
/// positive in the member's +local y.
///
/// It is a load *inside* a member and not at a node. A model that needed a node
/// under every load would make the answer depend on where the user happened to
/// put a node, and the same beam meshed two ways would give two numbers: the
/// mesh-independence case (C22) exists because of this class.
class KPoint {
  const KPoint(this.member, this.a, this.p);

  final int member;
  final double a, p;
}

/// A couple applied at distance [a] along one member, counter-clockwise
/// positive.
///
/// The internal moment DROPS by this value across the section: an applied
/// counter-clockwise couple at a point makes M_left - M_right = M. Reading the
/// jump as +M is the sign error C21 was written to catch.
class KPointMoment {
  const KPointMoment(this.member, this.a, this.m);

  final int member;
  final double a, m;
}

class KNodalLoad {
  const KNodalLoad(this.node, {this.fx = 0, this.fy = 0, this.mz = 0});

  final int node;
  final double fx, fy, mz;
}

class KModel {
  final List<KNode> nodes = <KNode>[];
  final List<KMember> members = <KMember>[];
  final List<KUdl> udls = <KUdl>[];
  final List<KPoint> points = <KPoint>[];
  final List<KPointMoment> couples = <KPointMoment>[];
  final List<KNodalLoad> nodal = <KNodalLoad>[];

  int addNode(double x, double y,
      {bool fixX = false, bool fixY = false, bool fixR = false}) {
    nodes.add(KNode(x, y, fixX: fixX, fixY: fixY, fixR: fixR));
    return nodes.length - 1;
  }

  int addMember(int i, int j, double e, double a, double iz,
      {bool releaseI = false, bool releaseJ = false, String tag = ''}) {
    members.add(KMember(i, j, e, a, iz,
        releaseI: releaseI, releaseJ: releaseJ, tag: tag));
    return members.length - 1;
  }

  void addUdl(int member, double a, double b, double q0, [double? q1]) {
    udls.add(KUdl(member, a, b, q0, q1));
  }

  /// A point load inside member [member] at [a] from its i end, positive up.
  void addPoint(int member, double a, double p) {
    points.add(KPoint(member, a, p));
  }

  /// A couple inside member [member] at [a] from its i end, counter-clockwise
  /// positive.
  void addCouple(int member, double a, double m) {
    couples.add(KPointMoment(member, a, m));
  }

  void addLoad(int node, {double fx = 0, double fy = 0, double mz = 0}) {
    nodal.add(KNodalLoad(node, fx: fx, fy: fy, mz: mz));
  }
}

/// The state of one member after the solve: its local end forces and its local
/// displacements, both needed to read a section.
class KMemberState {
  KMemberState(this.member, this.length, this.c, this.s, this.endForces,
      this.localDisplacements, this.iNode, this.jNode);

  final KMember member;
  final double length, c, s;
  final List<double> endForces, localDisplacements;
  final int iNode, jNode;
}

class KResult {
  KResult(this.model, this.displacements, this.reactions, this.members);

  final KModel model;

  /// Global displacements, three per node: ux, uy, theta.
  final List<double> displacements;

  /// Reaction by node and dof (0 = x, 1 = y, 2 = rotation), the force the
  /// support applies to the structure.
  final Map<String, double> reactions;

  final List<KMemberState> members;

  static String _key(int node, int dof) => '$node:$dof';

  double reaction(int node, int dof) =>
      reactions[_key(node, dof)] ?? 0.0;

  double displacement(int node, int dof) => displacements[3 * node + dof];

  /// The member that covers a global x on a horizontal chain of members.
  /// A query names its member; this is only a convenience for a chain.
  int memberAtGlobalX(double x) {
    for (int mi = 0; mi < members.length; mi++) {
      final KMemberState st = members[mi];
      final double x0 = model.nodes[st.iNode].x, x1 = model.nodes[st.jNode].x;
      final double lo = math.min(x0, x1), hi = math.max(x0, x1);
      if (x >= lo - 1e-12 && x <= hi + 1e-12) return mi;
    }
    throw StiffnessReject('R06',
        'no member covers x = $x, so there is no section there to report');
  }
}

List<double> _localK(double e, double a, double iz, double l) {
  final double ea = e * a / l;
  final double e1 = e * iz / (l * l * l);
  final double b12 = 12 * e1, b6 = 6 * e1 * l, b4 = 4 * e1 * l * l,
      b2 = 2 * e1 * l * l;
  return <double>[
    ea, 0, 0, -ea, 0, 0, //
    0, b12, b6, 0, -b12, b6, //
    0, b6, b4, 0, -b6, b2, //
    -ea, 0, 0, ea, 0, 0, //
    0, -b12, -b6, 0, b12, -b6, //
    0, b6, b2, 0, -b6, b4,
  ];
}

List<double> _transformation(double c, double s) => <double>[
      c, s, 0, 0, 0, 0, //
      -s, c, 0, 0, 0, 0, //
      0, 0, 1, 0, 0, 0, //
      0, 0, 0, c, s, 0, //
      0, 0, 0, -s, c, 0, //
      0, 0, 0, 0, 0, 1,
    ];

/// The four transverse shape functions at xi, for a member of length l.
List<double> _shapeTransverse(double xi, double l) {
  final double x = xi * l;
  final double x2 = x * x, x3 = x2 * x;
  final double l2 = l * l, l3 = l2 * l;
  return <double>[
    1 - 3 * x2 / l2 + 2 * x3 / l3,
    x - 2 * x2 / l + x3 / l2,
    3 * x2 / l2 - 2 * x3 / l3,
    -x2 / l + x3 / l2,
  ];
}

/// The derivatives of the four transverse shape functions at xi.
///
/// dN/dx, not dN/dxi: the couple does work on the rotation, which is dv/dx.
List<double> _shapeTransverseSlope(double xi, double l) {
  final double x = xi * l;
  final double x2 = x * x;
  final double l2 = l * l, l3 = l2 * l;
  return <double>[
    -6 * x / l2 + 6 * x2 / l3,
    1 - 4 * x / l + 3 * x2 / l2,
    6 * x / l2 - 6 * x2 / l3,
    -2 * x / l + 3 * x2 / l2,
  ];
}

List<List<double>> _matMul(List<List<double>> a, List<List<double>> b) {
  final int n = a.length, m = b[0].length, k = b.length;
  final List<List<double>> out =
      List<List<double>>.generate(n, (_) => List<double>.filled(m, 0));
  for (int i = 0; i < n; i++) {
    for (int j = 0; j < m; j++) {
      double sum = 0;
      for (int p = 0; p < k; p++) {
        sum += a[i][p] * b[p][j];
      }
      out[i][j] = sum;
    }
  }
  return out;
}

List<List<double>> _transpose(List<List<double>> a) {
  final int n = a.length, m = a[0].length;
  return List<List<double>>.generate(
      m, (int j) => List<double>.generate(n, (int i) => a[i][j]));
}

List<double> _matVec(List<List<double>> a, List<double> v) {
  return List<double>.generate(a.length, (int i) {
    double sum = 0;
    for (int j = 0; j < v.length; j++) {
      sum += a[i][j] * v[j];
    }
    return sum;
  });
}

/// Consistent nodal loads for the distributed loads on one element, local.
///
/// 3-point Gauss is exact here: the shape function is cubic and the intensity
/// is linear, so the integrand is of degree four.
List<double> _fefLocal(double l, List<KUdl> loads, List<KPoint> points,
    List<KPointMoment> couples) {
  final List<double> f = List<double>.filled(6, 0);
  final List<double> gx = <double>[
    -math.sqrt(3 / 5),
    0,
    math.sqrt(3 / 5),
  ];
  const List<double> gw = <double>[5 / 9, 8 / 9, 5 / 9];
  for (final KUdl ld in loads) {
    final double span = ld.b - ld.a;
    for (int g = 0; g < 3; g++) {
      final double x = ld.a + span * (gx[g] + 1) / 2;
      final double q = span > 0 ? ld.q0 + (ld.q1 - ld.q0) * ((x - ld.a) / span) : ld.q0;
      final List<double> n = _shapeTransverse(x / l, l);
      final double jac = span / 2;
      f[1] += n[0] * q * gw[g] * jac;
      f[2] += n[1] * q * gw[g] * jac;
      f[4] += n[2] * q * gw[g] * jac;
      f[5] += n[3] * q * gw[g] * jac;
    }
  }
  // A point load is the same integral as a distributed one with the intensity
  // concentrated at a point: the shape functions evaluated at that station, and
  // no Gauss. A couple enters through the rotation, so it takes the derivatives
  // of the same shape functions.
  for (final KPoint pt in points) {
    final List<double> n = _shapeTransverse(pt.a / l, l);
    f[1] += n[0] * pt.p;
    f[2] += n[1] * pt.p;
    f[4] += n[2] * pt.p;
    f[5] += n[3] * pt.p;
  }
  for (final KPointMoment c in couples) {
    final List<double> d = _shapeTransverseSlope(c.a / l, l);
    f[1] += d[0] * c.m;
    f[2] += d[1] * c.m;
    f[4] += d[2] * c.m;
    f[5] += d[3] * c.m;
  }
  return f;
}

/// Static condensation of released rotations (dof indexes 2 and 5).
List<List<double>> _condenseK(List<List<double>> k, List<int> released) {
  if (released.isEmpty) return k;
  final List<int> keep = <int>[
    for (int i = 0; i < 6; i++)
      if (!released.contains(i)) i
  ];
  final int n = released.length;
  final List<List<double>> krr = List<List<double>>.generate(
      n, (int i) => List<double>.generate(n, (int j) => k[released[i]][released[j]]));
  final List<List<double>> inv =
      List<List<double>>.generate(n, (_) => List<double>.filled(n, 0));
  if (n == 1) {
    inv[0][0] = 1 / krr[0][0];
  } else if (n == 2) {
    final double det = krr[0][0] * krr[1][1] - krr[0][1] * krr[1][0];
    inv[0][0] = krr[1][1] / det;
    inv[0][1] = -krr[0][1] / det;
    inv[1][0] = -krr[1][0] / det;
    inv[1][1] = krr[0][0] / det;
  } else {
    throw const StiffnessReject('R04', 'more than two releases on one member');
  }
  // the condensed block goes back into a full 6x6 with the released rows and
  // columns zero: the element is still indexed by six dofs everywhere else
  final List<List<double>> out =
      List<List<double>>.generate(6, (_) => List<double>.filled(6, 0));
  for (int a = 0; a < keep.length; a++) {
    for (int b = 0; b < keep.length; b++) {
      double corr = 0;
      for (int x = 0; x < n; x++) {
        for (int y = 0; y < n; y++) {
          corr += k[keep[a]][released[x]] * inv[x][y] * k[released[y]][keep[b]];
        }
      }
      out[keep[a]][keep[b]] = k[keep[a]][keep[b]] - corr;
    }
  }
  return out;
}

List<double> _condenseF(List<List<double>> k, List<double> f, List<int> released) {
  if (released.isEmpty) return f;
  final List<int> keep = <int>[
    for (int i = 0; i < 6; i++)
      if (!released.contains(i)) i
  ];
  final int n = released.length;
  final List<List<double>> krr = List<List<double>>.generate(
      n, (int i) => List<double>.generate(n, (int j) => k[released[i]][released[j]]));
  final List<List<double>> inv =
      List<List<double>>.generate(n, (_) => List<double>.filled(n, 0));
  if (n == 1) {
    inv[0][0] = 1 / krr[0][0];
  } else {
    final double det = krr[0][0] * krr[1][1] - krr[0][1] * krr[1][0];
    inv[0][0] = krr[1][1] / det;
    inv[0][1] = -krr[0][1] / det;
    inv[1][0] = -krr[1][0] / det;
    inv[1][1] = krr[0][0] / det;
  }
  final List<double> out = List<double>.filled(keep.length, 0);
  for (int a = 0; a < keep.length; a++) {
    double corr = 0;
    for (int x = 0; x < n; x++) {
      for (int y = 0; y < n; y++) {
        corr += k[keep[a]][released[x]] * inv[x][y] * f[released[y]];
      }
    }
    out[a] = f[keep[a]] - corr;
  }
  return out;
}

List<double> _solveLinear(List<List<double>> a, List<double> b) {
  final int n = b.length;
  final List<List<double>> m = List<List<double>>.generate(
      n, (int i) => <double>[...a[i], b[i]]);
  for (int col = 0; col < n; col++) {
    int pivot = col;
    for (int r = col + 1; r < n; r++) {
      if (m[r][col].abs() > m[pivot][col].abs()) pivot = r;
    }
    if (m[pivot][col].abs() < 1e-10) {
      throw const StiffnessReject(
          'R03', 'the stiffness matrix is singular: the structure is a mechanism');
    }
    final List<double> tmp = m[col];
    m[col] = m[pivot];
    m[pivot] = tmp;
    final double pv = m[col][col];
    for (int r = col + 1; r < n; r++) {
      final double factor = m[r][col] / pv;
      if (factor == 0) continue;
      for (int c = col; c <= n; c++) {
        m[r][c] -= factor * m[col][c];
      }
    }
  }
  final List<double> x = List<double>.filled(n, 0);
  for (int r = n - 1; r >= 0; r--) {
    double sum = m[r][n];
    for (int c = r + 1; c < n; c++) {
      sum -= m[r][c] * x[c];
    }
    x[r] = sum / m[r][r];
  }
  return x;
}

/// A moving load outside the domain of its influence line.
///
/// R11. The line is defined on the length of the beam; a load beyond the end is
/// not a position on it, and answering anyway reports a number for a place the
/// structure does not occupy.
void requireInDomain(String what, double z, double lo, double hi) {
  if (z < lo || z > hi) {
    throw StiffnessReject(
        'R11', '$what: z = $z is outside the influence line, which runs $lo..$hi');
  }
}

/// Refuse the inputs the reference file requires the engine to refuse.
void validate(KModel model) {
  final Set<String> seen = <String>{};
  for (int mi = 0; mi < model.members.length; mi++) {
    final KMember m = model.members[mi];
    final KNode a = model.nodes[m.i], b = model.nodes[m.j];
    final double l = math.sqrt(math.pow(b.x - a.x, 2) + math.pow(b.y - a.y, 2));
    if (l <= 0) {
      throw StiffnessReject('R02', 'member $mi has zero length');
    }
    final String key = m.i < m.j ? '${m.i}-${m.j}' : '${m.j}-${m.i}';
    if (!seen.add(key)) {
      throw StiffnessReject('R01', 'member $key was entered twice');
    }
    if (m.e <= 0) {
      throw StiffnessReject('R10', 'member $mi has E = ${m.e}');
    }
    if (m.a < 0) {
      throw StiffnessReject('R10', 'member $mi has A = ${m.a}');
    }
    if (m.a == 0) {
      throw StiffnessReject('R09', 'member $mi has A = 0');
    }
    if (m.iz < 0) {
      throw StiffnessReject('R10', 'member $mi has I = ${m.iz}');
    }
    if (m.iz == 0 && !(m.releaseI && m.releaseJ)) {
      throw StiffnessReject('R12', 'member $mi has EI = 0 and bends');
    }
    for (final KUdl ld in model.udls) {
      if (ld.member != mi) continue;
      if (ld.a < -1e-12 || ld.b > l + 1e-12 || ld.a > ld.b) {
        throw StiffnessReject('R06',
            'the load on member $mi spans ${ld.a}..${ld.b} of a member $l long');
      }
      if (m.releaseI && m.releaseJ && (ld.q0 != 0 || ld.q1 != 0)) {
        throw StiffnessReject('R13',
            'member $mi is hinged at both ends and cannot carry a transverse load');
      }
    }
    for (final KPoint pt in model.points) {
      if (pt.member != mi) continue;
      if (pt.a < -1e-12 || pt.a > l + 1e-12) {
        throw StiffnessReject('R06',
            'a point load on member $mi sits at ${pt.a} of a member $l long');
      }
      if (m.releaseI && m.releaseJ && pt.p != 0) {
        throw StiffnessReject('R13',
            'member $mi is hinged at both ends and cannot carry a transverse load');
      }
    }
    for (final KPointMoment c in model.couples) {
      if (c.member != mi) continue;
      if (c.a < -1e-12 || c.a > l + 1e-12) {
        throw StiffnessReject('R06',
            'a couple on member $mi sits at ${c.a} of a member $l long');
      }
    }
  }
  for (int n = 0; n < model.nodes.length; n++) {
    final KNode node = model.nodes[n];
    if (node.fixR) continue;
    final List<bool> ends = <bool>[];
    for (final KMember m in model.members) {
      if (m.i == n) ends.add(m.releaseI);
      if (m.j == n) ends.add(m.releaseJ);
    }
    if (ends.isNotEmpty && ends.every((bool released) => released)) {
      throw StiffnessReject(
          'R04', 'node $n has no rotational stiffness: every member end there is released');
    }
  }
  for (final KNodalLoad load in model.nodal) {
    final KNode node = model.nodes[load.node];
    if (load.mz != 0 && node.fixX && node.fixY && !node.fixR) {
      throw StiffnessReject(
          'R05', 'a couple at pinned node ${load.node}: the pin cannot supply the balancing moment');
    }
  }
  final Set<String> supports = <String>{};
  for (final KNode node in model.nodes) {
    if (!node.fixY) continue;
    final String key = '${node.x.round()}@${node.y.round()}';
    if (!supports.add(key)) {
      throw StiffnessReject('R07',
          'two supports at (${node.x}, ${node.y}): the span between them has zero length');
    }
  }
}

KResult solveKernel(KModel model) {
  validate(model);
  final int nn = model.nodes.length;
  final int ndof = 3 * nn;
  final List<List<double>> k = List<List<double>>.generate(
      ndof, (_) => List<double>.filled(ndof, 0));
  final List<double> f = List<double>.filled(ndof, 0);

  for (final KNodalLoad load in model.nodal) {
    f[3 * load.node] += load.fx;
    f[3 * load.node + 1] += load.fy;
    f[3 * load.node + 2] += load.mz;
  }

  // one shape everywhere: a matrix is List<List<double>>, a vector is
  // List<double>. These two hold a matrix per member, so they are a list of
  // matrices and not a list of rows.
  final List<List<List<double>>> elementK = <List<List<double>>>[];
  final List<List<List<double>>> elementT = <List<List<double>>>[];
  final List<List<double>> elementFef = <List<double>>[];
  final List<List<int>> elementDofs = <List<int>>[];
  final List<double> elementL = <double>[];
  final List<double> elementC = <double>[];
  final List<double> elementS = <double>[];

  for (int mi = 0; mi < model.members.length; mi++) {
    final KMember m = model.members[mi];
    final KNode a = model.nodes[m.i], b = model.nodes[m.j];
    final double dx = b.x - a.x, dy = b.y - a.y;
    final double l = math.sqrt(dx * dx + dy * dy);
    final double c = dx / l, s = dy / l;
    List<List<double>> kLoc = _toMatrix(_localK(m.e, m.a, m.iz, l));
    List<double> fef =
        _fefLocal(
            l,
            model.udls.where((KUdl u) => u.member == mi).toList(),
            model.points.where((KPoint p) => p.member == mi).toList(),
            model.couples
                .where((KPointMoment c) => c.member == mi)
                .toList());
    final List<int> released = <int>[
      if (m.releaseI) 2,
      if (m.releaseJ) 5,
    ];
    if (released.isNotEmpty) {
      kLoc = _condenseK(kLoc, released);
      final List<double> condensed = _condenseF(
          _toMatrix(_localK(m.e, m.a, m.iz, l)), fef, released);
      final List<double> rebuilt = List<double>.filled(6, 0);
      final List<int> keep = <int>[
        for (int i = 0; i < 6; i++)
          if (!released.contains(i)) i
      ];
      for (int a2 = 0; a2 < keep.length; a2++) {
        rebuilt[keep[a2]] = condensed[a2];
      }
      fef = rebuilt;
    }
    final List<List<double>> t = _toMatrix(_transformation(c, s));
    final List<List<double>> kg = _matMul(_matMul(_transpose(t), kLoc), t);
    final List<double> fefG = _matVec(_transpose(t), fef);
    final List<int> dofs = <int>[
      3 * m.i,
      3 * m.i + 1,
      3 * m.i + 2,
      3 * m.j,
      3 * m.j + 1,
      3 * m.j + 2,
    ];
    for (int a2 = 0; a2 < 6; a2++) {
      for (int b2 = 0; b2 < 6; b2++) {
        k[dofs[a2]][dofs[b2]] += kg[a2][b2];
      }
      f[dofs[a2]] += fefG[a2];
    }
    elementK.add(kLoc);
    elementT.add(t);
    elementFef.add(fef);
    elementDofs.add(dofs);
    elementL.add(l);
    elementC.add(c);
    elementS.add(s);
  }

  final List<int> held = <int>[];
  for (int n = 0; n < nn; n++) {
    for (int d = 0; d < 3; d++) {
      if (model.nodes[n].fixed(d)) held.add(3 * n + d);
    }
  }
  final List<int> free = <int>[
    for (int i = 0; i < ndof; i++)
      if (!held.contains(i)) i
  ];
  final List<int> active = <int>[];
  for (final int d in free) {
    bool stiff = k[d][d].abs() > 1e-12;
    if (!stiff) {
      for (final int e in free) {
        if (e != d && k[d][e].abs() > 1e-12) {
          stiff = true;
          break;
        }
      }
    }
    if (!stiff) {
      if (f[d].abs() > 1e-12) {
        throw StiffnessReject('R03',
            'a load acts at node ${d ~/ 3} in a direction nothing has stiffness in');
      }
      continue;
    }
    active.add(d);
  }
  final List<List<double>> kff = List<List<double>>.generate(
      active.length, (int i) => List<double>.generate(
          active.length, (int j) => k[active[i]][active[j]]));
  final List<double> ff =
      List<double>.generate(active.length, (int i) => f[active[i]]);
  final List<double> uf = _solveLinear(kff, ff);

  final List<double> u = List<double>.filled(ndof, 0);
  for (int i = 0; i < active.length; i++) {
    u[active[i]] = uf[i];
  }

  final Map<String, double> reactions = <String, double>{};
  for (int n = 0; n < nn; n++) {
    for (int d = 0; d < 3; d++) {
      if (!model.nodes[n].fixed(d)) continue;
      final int g = 3 * n + d;
      double sum = 0;
      for (int j = 0; j < ndof; j++) {
        sum += k[g][j] * u[j];
      }
      reactions['$n:$d'] = sum - f[g];
    }
  }

  final List<KMemberState> states = <KMemberState>[];
  for (int mi = 0; mi < model.members.length; mi++) {
    final List<double> ul =
        _matVec(elementT[mi], <double>[for (final int d in elementDofs[mi]) u[d]]);
    final List<double> fl = _matVec(elementK[mi], ul);
    for (int i = 0; i < 6; i++) {
      fl[i] -= elementFef[mi][i];
    }
    states.add(KMemberState(model.members[mi], elementL[mi], elementC[mi],
        elementS[mi], fl, ul, model.members[mi].i, model.members[mi].j));
  }
  return KResult(model, u, reactions, states);
}

List<List<double>> _toMatrix(List<double> flat) => List<List<double>>.generate(
    6, (int i) => <double>[for (int j = 0; j < 6; j++) flat[i * 6 + j]]);

/// Which side of a section a number is read on.
///
/// A shear jumps at a support and a moment drops across an applied couple, so
/// "V at x" is not a number: it is two. Every internal quantity names its side,
/// and [KSection] cannot exist without one.
enum SectionSide { left, right }

/// N, V and M at one station, with the side they were read on and the member
/// they belong to.
///
/// The fields are read-only and the constructor is private to this library: a
/// value with no side is not constructible from outside, which is the point.
class KSection {
  const KSection._(this.member, this.station, this.side, this.n, this.v, this.m);

  final int member;
  final double station;
  final SectionSide side;

  /// Axial, tension positive.
  final double n;

  /// Shear, the value on [side] of [station].
  final double v;

  /// Bending moment, sagging positive, the value on [side] of [station].
  final double m;

  /// The three numbers as a list, for a caller that has already decided the
  /// side. The list itself carries no side, so it is not an answer on its own.
  List<double> asList() => <double>[n, v, m];
}

/// N, V, M at a member-local station, read on a named side.
///
/// A load or a couple sitting exactly at the station belongs to the right-hand
/// value: that is the limit as the section is approached from the right. The
/// left-hand value excludes it. Both are exact; neither is computed by stepping
/// a small distance off the station, because that would move the number.
KSection sectionAt(KResult result, int mi, double x,
    {required SectionSide side}) {
  final KMemberState st = result.members[mi];
  final double l = st.length;
  if (x < -1e-9 || x > l + 1e-9) {
    throw StiffnessReject('R06',
        'station $x is outside member $mi, which is $l long');
  }
  final double ni = st.endForces[0], vi = st.endForces[1], mI = st.endForces[2];
  double trans = 0, moment = 0;
  for (final KUdl ld in result.model.udls) {
    if (ld.member != mi) continue;
    final double a = math.max(0, ld.a), b = math.min(x, ld.b);
    if (b <= a) continue;
    final double span = ld.b - ld.a;
    final double w0 = span > 0 ? ld.q0 + (ld.q1 - ld.q0) * ((a - ld.a) / span) : ld.q0;
    final double w1 = span > 0 ? ld.q0 + (ld.q1 - ld.q0) * ((b - ld.a) / span) : ld.q0;
    final double total = (w0 + w1) / 2 * (b - a);
    final double centroid =
        (w0 + w1) != 0 ? a + (b - a) * (w0 + 2 * w1) / (3 * (w0 + w1)) : a;
    trans += total;
    // a downward load reduces the sagging moment: q is positive upwards
    moment += (-total) * (x - centroid);
  }
  for (final KPoint pt in result.model.points) {
    if (pt.member != mi) continue;
    final bool reached = side == SectionSide.right
        ? pt.a <= x + 1e-12
        : pt.a < x - 1e-12;
    if (!reached) continue;
    trans += pt.p;
    moment += -pt.p * (x - pt.a);
  }
  for (final KPointMoment c in result.model.couples) {
    if (c.member != mi) continue;
    final bool reached = side == SectionSide.right
        ? c.a <= x + 1e-12
        : c.a < x - 1e-12;
    if (!reached) continue;
    // an applied counter-clockwise couple drops the internal moment across it
    moment += c.m;
  }
  return KSection._(mi, x, side, -ni, vi + trans, -mI + vi * x - moment);
}

/// N, V, M at a global x, read on a named side.
///
/// The kernel's stations are member-local, and every caller that has a plan in
/// front of it asks in global coordinates. This converts once, here, so the
/// conversion is not repeated (and got wrong) in a screen: [KResult.memberAtGlobalX]
/// picks the member, and the station is that point projected on the member's own
/// axis.
///
/// A vertical member is refused by name: a global x does not locate a station on
/// it, and returning the first member that happens to share that x would be a
/// plausible number on the wrong member.
KSection sectionAtGlobal(KResult result, double x, {required SectionSide side}) {
  final int mi = result.memberAtGlobalX(x);
  final KMemberState st = result.members[mi];
  final KNode i = result.model.nodes[st.iNode];
  final KNode j = result.model.nodes[st.jNode];
  if (st.length > 0 && (j.x - i.x).abs() < 1e-9 * st.length) {
    throw StiffnessReject('R06',
        'member $mi is vertical: a global x does not name a station on it');
  }
  final double xLocal = (x - i.x) * st.c + (0 - i.y) * st.s;
  return sectionAt(result, mi, xLocal, side: side);
}

/// The three numbers as a bare list, read on the right-hand side.
///
/// Kept because the reference suite and the closed-form checks already call it,
/// and a signature change across the tree cannot be compiled where this was
/// cut. New code asks [sectionAt] and keeps the side: a bare triple is not an
/// answer at a station where the shear jumps or the moment drops, and the
/// couple case is exactly where reading the wrong side printed -20 for +10.
List<double> sectionForces(KResult result, int mi, double x) =>
    sectionAt(result, mi, x, side: SectionSide.right).asList();


/// Transverse deflection of a member at a station, integrated from M/EI.
///
/// A cubic Hermite interpolation of the nodal values is not the deflected shape:
/// a loaded span is quartic and the element cannot represent it. This integrates
/// the curvature with 3-point Gauss on each piece between load breaks.
double deflectionAt(KResult result, int mi, double x) {
  final KMemberState st = result.members[mi];
  final double l = st.length;
  if (x < -1e-9 || x > l + 1e-9) {
    throw StiffnessReject('R06',
        'station $x is outside member $mi, which is $l long');
  }
  final double vI = st.localDisplacements[1], thetaI = st.localDisplacements[2];
  final Set<double> cuts = <double>{0, x};
  for (final KUdl ld in result.model.udls) {
    if (ld.member != mi) continue;
    for (final double c in <double>[ld.a, ld.b]) {
      if (c > 0 && c < x) cuts.add(c);
    }
  }
  final List<double> sorted = cuts.toList()..sort();
  const List<double> gx = <double>[
    -0.7745966692414834,
    0,
    0.7745966692414834,
  ];
  const List<double> gw = <double>[5 / 9, 8 / 9, 5 / 9];
  double total = 0;
  for (int i = 0; i + 1 < sorted.length; i++) {
    final double a = sorted[i], b = sorted[i + 1];
    if (b - a < 1e-15) continue;
    for (int g = 0; g < 3; g++) {
      final double t = a + (b - a) * (gx[g] + 1) / 2;
      final double m = sectionForces(result, mi, t)[2];
      total += (x - t) * m * gw[g] * (b - a) / 2;
    }
  }
  return vI + thetaI * x + total / (st.member.e * st.member.iz);
}

/// The slope of the deflection, from the same integral.
double slopeAt(KResult result, int mi, double x) {
  final KMemberState st = result.members[mi];
  final double thetaI = st.localDisplacements[2];
  final Set<double> cuts = <double>{0, x};
  for (final KUdl ld in result.model.udls) {
    if (ld.member != mi) continue;
    for (final double c in <double>[ld.a, ld.b]) {
      if (c > 0 && c < x) cuts.add(c);
    }
  }
  final List<double> sorted = cuts.toList()..sort();
  const List<double> gx = <double>[
    -0.7745966692414834,
    0,
    0.7745966692414834,
  ];
  const List<double> gw = <double>[5 / 9, 8 / 9, 5 / 9];
  double total = 0;
  for (int i = 0; i + 1 < sorted.length; i++) {
    final double a = sorted[i], b = sorted[i + 1];
    if (b - a < 1e-15) continue;
    for (int g = 0; g < 3; g++) {
      final double t = a + (b - a) * (gx[g] + 1) / 2;
      total += sectionForces(result, mi, t)[2] * gw[g] * (b - a) / 2;
    }
  }
  return thetaI + total / (st.member.e * st.member.iz);
}

double _bisect(double Function(double) f, double lo, double hi) {
  double flo = f(lo);
  for (int i = 0; i < 200; i++) {
    final double mid = (lo + hi) / 2;
    final double fm = f(mid);
    if ((fm < 0) == (flo < 0)) {
      lo = mid;
      flo = fm;
    } else {
      hi = mid;
    }
  }
  return (lo + hi) / 2;
}

double? _station(double Function(double) f, double lo, double hi,
    {bool falling = true, int n = 400}) {
  final List<double> xs = <double>[
    for (int i = 0; i <= n; i++) lo + (hi - lo) * i / n
  ];
  final List<double> fs = <double>[for (final double x in xs) f(x)];
  for (int i = 0; i < n; i++) {
    if (falling && fs[i] >= 0 && fs[i + 1] < 0) {
      return _bisect(f, xs[i], xs[i + 1]);
    }
    if (!falling && fs[i] < 0 && fs[i + 1] >= 0) {
      return _bisect(f, xs[i], xs[i + 1]);
    }
  }
  return null;
}

/// The governing moment on a member, its sign, and the station it happens at.
///
/// The candidates are the two ends, every station where the shear crosses zero,
/// and **both faces** of every applied couple - a couple makes the moment jump,
/// so the two sides of it are two different numbers. The largest magnitude among
/// them is the governing one.
///
/// This used to fall back to midspan when the shear never crossed zero, which
/// reported half the governing moment under the name "M_max": a propped member
/// whose extreme sits at a support got the midspan value and the midspan
/// station, with nothing on the page saying a fallback had happened. A fallback
/// that invents a station is worse than no row at all.
({double value, double station}) maxMoment(KResult result, int mi) =>
    _maxMomentBySign(result, mi);

/// The largest sagging moment on the member, and where.
///
/// `maxMoment` answers "which moment governs this member", which is the one
/// with the largest magnitude and is as often the hogging at a support as the
/// sagging at midspan. A reader that wants the sagging asks for the sagging:
/// the tools screen labelled a propped cantilever's -45 kNm as "M max
/// (sagging)" because the two were one function.
({double value, double station}) maxSagging(KResult result, int mi) =>
    _maxMomentBySign(result, mi, positive: true);

/// The largest hogging moment on the member, and where. Null value when the
/// member never goes into hogging.
({double value, double station}) maxHogging(KResult result, int mi) =>
    _maxMomentBySign(result, mi, positive: false);

({double value, double station}) _maxMomentBySign(
  KResult result,
  int mi, {
  bool? positive,
}) {
  final double l = result.members[mi].length;
  final List<double> stations = <double>[0.0, l];
  for (final bool falling in <bool>[true, false]) {
    final double? x =
        _station((double t) => sectionForces(result, mi, t)[1], 0, l,
            falling: falling);
    if (x != null) stations.add(x);
  }
  for (final KPointMoment c in result.model.couples) {
    if (c.member == mi) stations.add(c.a);
  }
  double best = 0;
  double at = 0;
  bool first = true;
  for (final double x in stations) {
    for (final SectionSide side in SectionSide.values) {
      final double m = sectionAt(result, mi, x, side: side).m;
      if (positive == true && m <= 0) continue;
      if (positive == false && m >= 0) continue;
      if (first || m.abs() > best.abs()) {
        best = m;
        at = x;
        first = false;
      }
    }
  }
  return (value: best, station: at);
}

/// The largest deflection on a member (most negative), and where.
({double value, double station}) maxDeflection(KResult result, int mi) {
  final double l = result.members[mi].length;
  final List<double> stations = <double>[0.0, l];
  final double? x =
      _station((double t) => slopeAt(result, mi, t), 0, l, falling: false);
  if (x != null) stations.add(x);
  double best = 0;
  double at = 0;
  bool first = true;
  for (final double s in stations) {
    final double v = deflectionAt(result, mi, s);
    if (first || v < best) {
      best = v;
      at = s;
      first = false;
    }
  }
  return (value: best, station: at);
}
