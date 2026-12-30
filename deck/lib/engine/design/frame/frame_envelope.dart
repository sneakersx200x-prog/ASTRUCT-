/// The envelope of a frame: the largest and smallest end force each member sees
/// over every load case that was solved, with the name of the case that
/// produced it.
///
/// A frame is not designed on one case. The column that carries the worst
/// moment in one pattern is not the column that carries the worst axial in
/// another, and a drawing that shows one case is a drawing of a state that may
/// never happen. The engine computes the extremes here, once, so a screen or a
/// sheet reads them instead of running its own maximum over the same numbers.
library;

import 'dart:math' as math;

import './frame_solver.dart';

/// One case, solved, with the name a designer gives it.
class FrameCase {
  const FrameCase(this.name, this.result);
  final String name;
  final FrameResult result;
}

/// The extremes of one member over the cases.
class FrameMemberEnvelope {
  const FrameMemberEnvelope({
    required this.member,
    required this.maxM,
    required this.minM,
    required this.maxMAtJ,
    required this.maxMCase,
    required this.endMomentIKNm,
    required this.endMomentJKNm,
    required this.minMCase,
    required this.maxV,
    required this.minV,
    required this.maxVCase,
    required this.minVCase,
    required this.maxN,
    required this.minN,
    required this.maxNCase,
    required this.minNCase,
  });

  final int member;

  /// The end moments, kN.m: the larger and the smaller of the two ends over all
  /// the cases, and the case each came from.
  final double maxM, minM;
  final bool maxMAtJ;
  final String maxMCase, minMCase;

  /// The moment at each end, kN.m: the one with the larger magnitude over the
  /// cases, signed as it acts.
  ///
  /// [maxM] and [minM] are the largest and smallest of the two ends over all
  /// the cases - a pair for the member, not a pair for its ends. A reader that
  /// needs the end a member is bolted at has to be given the end, and a joint
  /// at the base carries a moment that the member's own governing end never
  /// reports: the column's largest moment is at its top, so the base had no
  /// number at all and the drawing printed none.
  final double endMomentIKNm, endMomentJKNm;

  /// The shear and the axial, kN, as the largest magnitude either end sees,
  /// signed as it acts. A shear is reported by magnitude because a designer
  /// checks a section against |V|; the sign says which way it acts.
  final double maxV, minV;
  final String maxVCase, minVCase;
  final double maxN, minN;
  final String maxNCase, minNCase;

  /// The case that governs this member: the one its largest moment came from.
  String get governingCase => maxMCase;
}

/// The envelope of the whole frame.
class FrameEnvelope {
  const FrameEnvelope({required this.members, required this.cases});
  final List<FrameMemberEnvelope> members;
  final List<String> cases;

  int get caseCount => cases.length;

  FrameMemberEnvelope? of(int member) {
    for (final m in members) {
      if (m.member == member) return m;
    }
    return null;
  }

  /// The case that governs the frame: the one behind the largest moment
  /// anywhere in it. A sheet says this, because a reader who is shown an
  /// envelope has to be told which case it was drawn from.
  String get governingCase {
    var best = 0.0;
    var name = cases.isEmpty ? '' : cases.first;
    for (final m in members) {
      if (m.maxM.abs() > best) {
        best = m.maxM.abs();
        name = m.maxMCase;
      }
      if (m.minM.abs() > best) {
        best = m.minM.abs();
        name = m.minMCase;
      }
    }
    return name;
  }
}

/// The envelope over the solved cases, or null when there is nothing to
/// envelope.
///
/// [memberEndForces] is in the solver's own global axes: Fx at i, Fy at i, M at
/// i, Fx at j, Fy at j, M at j. The axial of a member is the force along its
/// own length, which is Fx for a horizontal member and Fy for a vertical one,
/// so the two are separated by the member's direction rather than by an index
/// that is only right for beams.
FrameEnvelope? envelopeOfFrame(Frame frame, List<FrameCase> cases) {
  if (cases.isEmpty || frame.members.isEmpty) return null;
  final members = <FrameMemberEnvelope>[];

  for (var i = 0; i < frame.members.length; i++) {
    final member = frame.members[i];
    final a = frame.nodes[member.i];
    final b = frame.nodes[member.j];
    final vertical = (b.y - a.y).abs() > (b.x - a.x).abs();
    final axialIndex = vertical ? 1 : 0;
    final shearIndex = vertical ? 0 : 1;

    double? maxM, minM, maxV, minV, maxN, minN;
    double? endI, endJ;
    var maxMAtJ = false;
    var maxMCase = cases.first.name, minMCase = cases.first.name;
    var maxVCase = cases.first.name, minVCase = cases.first.name;
    var maxNCase = cases.first.name, minNCase = cases.first.name;

    for (final c in cases) {
      if (i >= c.result.memberEndForces.length) continue;
      final f = c.result.memberEndForces[i];
      if (f.length < 6) continue;
      for (final atJ in [false, true]) {
        final m = f[atJ ? 5 : 2];
        // The end's own extreme, kept apart from the member's pair: the same
        // magnitude test, one end at a time.
        if (atJ) {
          if (endJ == null || m.abs() > endJ.abs()) endJ = m;
        } else {
          if (endI == null || m.abs() > endI.abs()) endI = m;
        }
        if (maxM == null || m > maxM) {
          maxM = m;
          maxMAtJ = atJ;
          maxMCase = c.name;
        }
        if (minM == null || m < minM) {
          minM = m;
          minMCase = c.name;
        }
      }
      final vI = f[shearIndex], vJ = f[3 + shearIndex];
      final v = vI.abs() >= vJ.abs() ? vI : vJ;
      if (maxV == null || v > maxV) {
        maxV = v;
        maxVCase = c.name;
      }
      if (minV == null || v < minV) {
        minV = v;
        minVCase = c.name;
      }
      final nI = f[axialIndex], nJ = f[3 + axialIndex];
      final n = nI.abs() >= nJ.abs() ? nI : nJ;
      if (maxN == null || n > maxN) {
        maxN = n;
        maxNCase = c.name;
      }
      if (minN == null || n < minN) {
        minN = n;
        minNCase = c.name;
      }
    }

    if (maxM == null) continue;
    members.add(
      FrameMemberEnvelope(
        member: i,
        maxM: maxM,
        minM: minM!,
        maxMAtJ: maxMAtJ,
        maxMCase: maxMCase,
        minMCase: minMCase,
        endMomentIKNm: endI ?? 0,
        endMomentJKNm: endJ ?? 0,
        maxV: maxV!,
        minV: minV!,
        maxVCase: maxVCase,
        minVCase: minVCase,
        maxN: maxN!,
        minN: minN!,
        maxNCase: maxNCase,
        minNCase: minNCase,
      ),
    );
  }
  if (members.isEmpty) return null;
  return FrameEnvelope(members: members, cases: [for (final c in cases) c.name]);
}

/// The largest magnitude in a list, for a caller that wants one number.
double largestMagnitude(Iterable<double> values) =>
    values.isEmpty ? 0 : values.map((v) => v.abs()).reduce(math.max);
