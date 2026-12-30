/// Plane trusses for the internal-force screen.
///
/// Joints carry 2 degrees of freedom (u, v). A member is a two-force bar, so
/// its only internal force is N, reported in tension positive.
library;

import 'dart:math' as math;

enum TrussSupport { pin, roller }

/// The truss's refusals, as dictionary keys. The engine holds the key; the page
/// holds the sentence.
const String kTrussTooFewJoints = 'a truss needs at least 3 joints';
const String kTrussNoMembers = 'the truss has no members';
const String kTrussNoSupport = 'the truss has no support';
const String kTrussOneSupport = 'one support is not enough: add a second one';
const String kTrussMemberOffJoint = 'a member joins a joint that does not exist';
const String kTrussMemberLoop = 'a member joins a joint to itself';
const String kTrussMemberZeroLength = 'a member has zero length';

class TrussJoint {
  const TrussJoint(this.x, this.y);
  final double x;
  final double y;
}

class TrussMember {
  const TrussMember(this.i, this.j, {this.label = ''});
  final int i;
  final int j;
  final String label;
}

class TrussModel {
  TrussModel({
    required this.joints,
    required this.members,
    required this.supports,
    this.loads = const {},
    this.label = '',
  });

  final List<TrussJoint> joints;
  final List<TrussMember> members;

  /// joint index -> support kind
  final Map<int, TrussSupport> supports;

  /// joint index -> (Fx, Fy), in kN, y upward.
  final Map<int, (double, double)> loads;

  final String label;

  double memberLength(TrussMember m) {
    final a = joints[m.i], b = joints[m.j];
    return math.sqrt(math.pow(b.x - a.x, 2) + math.pow(b.y - a.y, 2));
  }

  /// Why this truss cannot be solved: the dictionary's key, and the slots it
  /// takes. Null when it is usable.
  ///
  /// A key and not the sentence: an English page cannot print an Arabic
  /// refusal, and the engine has no business holding the words of the page.
  String? get problemKey {
    if (joints.length < 3) return kTrussTooFewJoints;
    if (members.isEmpty) return kTrussNoMembers;
    if (supports.isEmpty) return kTrussNoSupport;
    if (supports.length == 1) return kTrussOneSupport;
    for (final m in members) {
      if (m.i < 0 || m.i >= joints.length || m.j < 0 || m.j >= joints.length) {
        return kTrussMemberOffJoint;
      }
      if (m.i == m.j) return kTrussMemberLoop;
      if (memberLength(m) < 1e-9) return kTrussMemberZeroLength;
    }
    return null;
  }

  /// The slots [problemKey] takes. The joint count is the one number a refusal
  /// names, and it is in the key's own sentence rather than in a slot: every
  /// truss with too few joints has the same three.
  List<String> get problemArgs => const <String>[];
}
