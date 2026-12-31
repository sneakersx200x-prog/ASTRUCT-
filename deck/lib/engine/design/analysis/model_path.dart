// A member chain in a model, and the check that it goes somewhere.
//
// The kernel takes members in any order and solves them: an assembly does not
// care which way a member was drawn, and it should not. A *path* does. A node
// list that jumps backwards along the beam still assembles and still solves, and
// the answer is a plausible number on a structure that does not exist: a first
// attempt at the combination case (C24) put nodes at 0, 3, 1.5, 6 and returned
// 78 kN.m against a true 54, and nothing in the output said so.
//
// So the builders do not sort the path and carry on. They refuse, and they name
// the node that broke the order. A silent sort hides that the caller's input was
// wrong, and the caller is the one who has to know.
//
// The axis is the path's own, first node to last: a column drawn upwards is a
// monotonic path, and a check that demanded increasing x would refuse every
// vertical member in every frame.

import 'dart:math' as math;

import 'stiffness_kernel.dart';

/// The node ids a chain of members walks through, in order.
///
/// The chain must be connected end to end. A member that does not share a node
/// with the one before it is not a longer path, it is two paths, and joining
/// them would invent a member that nobody drew: refused by name, with both
/// member indexes.
List<int> nodePathOf(KModel model, List<int> members, {String what = 'the path'}) {
  if (members.isEmpty) {
    throw StiffnessReject('R14', '$what has no members');
  }
  for (final int mi in members) {
    if (mi < 0 || mi >= model.members.length) {
      throw StiffnessReject('R14', '$what names member $mi, which does not exist');
    }
  }
  final KMember first = model.members[members.first];
  final List<int> path = <int>[first.i, first.j];
  for (int k = 1; k < members.length; k++) {
    final KMember m = model.members[members[k]];
    final int last = path.last;
    if (m.i == last) {
      path.add(m.j);
    } else if (m.j == last) {
      path.add(m.i);
    } else {
      throw StiffnessReject('R14',
          '$what is not a chain: member ${members[k]} runs ${m.i}..${m.j} and does not '
          'continue from node $last (member ${members[k - 1]} ends there)');
    }
  }
  return path;
}

/// The station of every node on the path's own axis, measured from its first
/// node. Positive in the direction the path travels.
List<double> pathStations(KModel model, List<int> nodePath) {
  final KNode a = model.nodes[nodePath.first];
  final KNode b = model.nodes[nodePath.last];
  final double dx = b.x - a.x, dy = b.y - a.y;
  final double length = math.sqrt(dx * dx + dy * dy);
  if (length < 1e-12) {
    throw StiffnessReject('R14',
        'the path starts and ends at the same point (${a.x}, ${a.y}): it has no axis to be monotonic along');
  }
  final double cx = dx / length, cy = dy / length;
  return <double>[
    for (final int n in nodePath)
      (model.nodes[n].x - a.x) * cx + (model.nodes[n].y - a.y) * cy,
  ];
}

/// Refuses a path whose stations do not advance, naming the node that breaks it.
///
/// Strictly increasing with a 1e-9 floor: a repeated station is a zero-length
/// step, which is the same defect as a zero-length member and gets the same
/// answer. The refusal is thrown, never repaired: the caller's input is wrong
/// and it is the caller's to fix.
List<double> requireMonotonicPath(KModel model, List<int> nodePath,
    {String what = 'the path'}) {
  if (nodePath.length < 2) {
    throw StiffnessReject('R14', '$what has ${nodePath.length} node(s): a path needs two');
  }
  final List<double> s = pathStations(model, nodePath);
  for (int k = 1; k < s.length; k++) {
    if (s[k] <= s[k - 1] + 1e-9) {
      throw StiffnessReject('R14',
          '$what does not advance: node ${nodePath[k]} sits at ${s[k].toStringAsFixed(6)} '
          'along the path, behind node ${nodePath[k - 1]} at ${s[k - 1].toStringAsFixed(6)}. '
          'Refused, not sorted: a sorted path hides that the input was wrong');
    }
  }
  return s;
}

/// The two checks a builder runs before it hands a model to the kernel.
List<double> requireModelPath(KModel model, List<int> members,
    {String what = 'the path'}) {
  final List<int> nodes = nodePathOf(model, members, what: what);
  return requireMonotonicPath(model, nodes, what: what);
}
