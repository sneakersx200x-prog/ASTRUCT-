// The joint's moments, written once.
//
// Two frames in this engine produce a column's joint moment: the space frame
// (`frame3Envelope`, gravity and the lateral cases together) and the plane
// frame (`solveLineFrameEnveloped`, one beam line and the columns under it).
// The column design reads the space frame when the project has lateral cases
// and the plane frame when it does not, so one building reads its joints from
// one solver and another from the other - and each solver divides the joint its
// own way.
//
// Measured on the reference building, C8 at the first storey: the space frame
// gives that joint 200.01 kN.m under gravity and seismic together, the plane
// frame gives its line's columns 59.47 at the top envelope, and the column's own
// section is sized on a biaxial equivalent of 176.22. Three numbers for one
// joint, and only one of them designs anything.
//
// This file is the one place a joint's moments are written. The readers -
// the column design, the beam design, the joint check, the footing - take
// [JointMoments] and read the same number, and a solver that disagrees is a
// comparison row that says which one governed, not a second source.
//
// A record with no joints carries the reason it has none. An empty map is not
// an answer: a joint nobody analysed and a joint with no moment are the same
// shape and different buildings.

import '../model/building_model.dart';
import 'stiffness_factors.dart';
import '../misc/frame3_for_model.dart';

/// One column's moment at one joint, as the frame analysis wrote it.
class JointMoment {
  const JointMoment({
    required this.columnId,
    required this.storey,
    required this.mxKNm,
    required this.myKNm,
    required this.caseX,
    required this.caseY,
    required this.axialKN,
  });

  /// The column, by the model's own name.
  final String columnId;

  /// 1 for the first storey above the base, the building's numbering.
  final int storey;

  /// The largest |M| in each plane over every case solved, and the case it came
  /// from. Both are the envelope's own numbers: a moment without the case that
  /// produced it cannot be traced, and a row that prints only the number is a
  /// row nobody can check.
  final double mxKNm, myKNm;
  final String caseX, caseY;

  /// The axial the frame carried at this joint, kN, compression positive. Null
  /// when the solve did not report one.
  final double? axialKN;

  String get key => '$columnId@$storey';
}

/// Every joint the analysis reached, and where they came from.
class JointMoments {
  const JointMoments({
    required this.byKey,
    required this.source,
    this.beamMoments = const <BeamEnvelopeMoment>[],
    this.refusal,
  });

  /// A record that has no joints, and the sentence that says why.
  const JointMoments.refused(this.refusal)
      : byKey = const <String, JointMoment>{},
        beamMoments = const <BeamEnvelopeMoment>[],
        source = '';

  final Map<String, JointMoment> byKey;

  /// Every beam's worst end moment, by member label, from the same solve. The
  /// beam design reads this instead of asking its own frame for a number the
  /// column's frame already produced.
  final List<BeamEnvelopeMoment> beamMoments;

  /// The solve that wrote these numbers, so a row can say which one it read.
  final String source;

  /// Why there are no joints, or null when there are.
  final String? refusal;

  bool get isEmpty => byKey.isEmpty;
  bool get ok => refusal == null && byKey.isNotEmpty;
  int get length => byKey.length;

  JointMoment? at(String columnId, int storey) => byKey['$columnId@$storey'];

  /// The storeys this column has a joint at, ascending.
  List<int> storeysOf(String columnId) => <int>[
    for (final JointMoment m in byKey.values)
      if (m.columnId == columnId) m.storey,
  ]..sort();
}

/// The joint moments of one building, from the space frame.
///
/// The space frame is the solver that carries the lateral cases, so it is the
/// one that writes the record. A project with no grade has no frame and a
/// project with no lateral cases has no space frame: both come back as a
/// refusal that names itself, never as an empty map.
JointMoments jointMomentsOf(
  BuildingModel model, {
  required double? fcuMpa,
  required List<LateralCase> lateralCases,
  Map<String, int>? columnSideMmByCode,
  int floorsPerGroup = 3,
  double? fcuForBeams,
  double? fyForBeams,
  StiffnessFactors stiffness = StiffnessFactors.cracked,

  /// Whether the footing is designed to resist moment: a fixed base halves the
  /// bottom storey's column moment, and the record has to be the same frame the
  /// design's own solver would build.
  bool baseMomentDesigned = false,
}) {
  if (fcuMpa == null) {
    return const JointMoments.refused(
      'the joint moments need the concrete grade: a frame solved without one '
      'is a frame of another building',
    );
  }
  if (lateralCases.isEmpty) {
    return const JointMoments.refused(
      'the joint moments need the lateral cases: a space frame with none is a '
      'frame the design then reads as gravity-only, and nothing says so',
    );
  }
  // The envelope or its reason. The frame throws when a beam line has no
  // design, and every caller of this record already reads a refusal: letting
  // the throw through turned a building one input short of a design into a
  // `Bad state` in the column design.
  final Frame3EnvelopeAttempt attempt = attemptFrame3Envelope(
    model,
    fcuMpa: fcuMpa,
    columnSideMmByCode: columnSideMmByCode,
    floorsPerGroup: floorsPerGroup,
    fcuForBeams: fcuForBeams,
    fyForBeams: fyForBeams,
    lateralCases: lateralCases,
    stiffness: stiffness,
    baseMomentDesigned: baseMomentDesigned,
  );
  final Frame3Envelope? maybeEnv = attempt.envelope;
  if (maybeEnv == null) {
    return JointMoments.refused(attempt.refusal ?? 'the frame did not solve');
  }
  final Frame3Envelope env = maybeEnv;
  final out = <String, JointMoment>{};
  for (final ColumnEnvelopeMoment m in env.moments) {
    final JointMoment jm = JointMoment(
      columnId: m.columnId,
      storey: m.storey,
      mxKNm: m.momentXKNm,
      myKNm: m.momentYKNm,
      caseX: m.governingCaseX,
      caseY: m.governingCaseY,
      axialKN: env.columnAxialsKN['C:${m.columnId}@${m.storey}'] ??
          env.columnAxialsKN[m.columnId],
    );
    out[jm.key] = jm;
  }
  if (out.isEmpty) {
    return const JointMoments.refused(
      'the space frame solved and reached no joint: a frame with no columns in '
      'it is a defect, not a building without moments',
    );
  }
  return JointMoments(
    byKey: out,
    beamMoments: env.beamMoments,
    source: 'the space frame, ${env.casesSolved.length} case(s) '
        '${env.casesMissing.isEmpty ? '' : 'with ${env.casesMissing.length} missing'}',
  );
}
