// The base shear, from the project to a number the frame can use.
//
// The read path from the project's own seismic blob to a value had no caller:
// `decodeSeismicInput` was written and nothing in lib called it, which is a read
// path nobody reads. This file is its first caller, and it is in `results`
// because it runs a design engine: an input file may not import one.
import '../design/seismic/seismic_engine.dart';
import '../input/project/project.dart';
import '../input/project/seismic_inputs.dart';
import '../input/project/seismic_project.dart';

/// The seismic run this project's own inputs produce, or null when the project
/// never had any.
///
/// Null here is one thing only: the engineer has not been on the seismic page
/// for this project, so the file carries no input blob. It is not "the run
/// stopped" - that answer is a [SeismicReport] with no values and the gates
/// that stopped it, and a caller that wants a number has to look at both.
///
/// The frame asked for a base shear and got 0.12 W instead. A coefficient that
/// nobody stated is the plausible-but-wrong number this module exists to stop:
/// 0.12 W is a number, it prints, and it is nobody's design.
SeismicReport? seismicReportOf(Project project) {
  final String? raw = project.value<String>(kSeismicModule, kSeismicInputKey);
  final SeismicInput? input = decodeSeismicInput(raw);
  if (input == null) return null;
  return SeismicActions.run(input);
}

/// The building's design base shear, after the P-Delta amplification, in kN.
///
/// Null when the project carries no seismic input, and null when the run was
/// refused: in both cases the frame has no number and must say so rather than
/// take a default. The reason is one call away in [seismicReportOf].
double? designBaseShearKNOf(Project project) =>
    seismicReportOf(project)?.values?.designBaseShearKN;

/// How many frames resist lateral load in this direction, or null.
///
/// Required, and required means no default: one frame carrying the building is
/// a real assumption and it is not this function's to make. A project that has
/// not said how many frames it has gets no lateral load, and the frame says why
/// rather than dividing by a one nobody entered.
int? framesInDirectionOf(Project project) {
  final Object? v = project.modules[kSeismicModule]?[kFramesInDirectionKey];
  final int? n = v is num ? v.toInt() : int.tryParse('$v');
  if (n == null || n < 1) return null;
  return n;
}

/// Stores the count. It is a value the engineer enters, so it is written the
/// way the seismic input is: one key, no default beside it.
void setFramesInDirection(Project project, int? count) {
  final Map<String, dynamic> m =
      project.modules[kSeismicModule] ?? <String, dynamic>{};
  if (count == null || count < 1) {
    m.remove(kFramesInDirectionKey);
  } else {
    m[kFramesInDirectionKey] = count;
  }
  project.modules[kSeismicModule] = m;
}

/// The lateral load one frame carries: the building's design base shear divided
/// by the number of frames that resist in that direction, in kN.
///
/// Null when the project has no seismic input, when the run was refused, or
/// when the frame count is not stated. The division is a stated step and not a
/// hidden one: [lateralShareStep] writes the sentence the result prints beside
/// the joint moments, so a reader can see where the number came from.
double? frameLateralLoadKN(Project project) {
  final double? vb = designBaseShearKNOf(project);
  final int? n = framesInDirectionOf(project);
  if (vb == null || n == null) return null;
  return vb / n;
}

/// The sentence the result prints for the division, or null when there is no
/// division to print.
///
/// Equal distribution among identical frames is the assumption, and it is said
/// out loud here rather than implied by a bare quotient.
String? lateralShareStep(Project project) {
  final double? vb = designBaseShearKNOf(project);
  final int? n = framesInDirectionOf(project);
  if (vb == null || n == null) return null;
  final String share = (vb / n).toStringAsFixed(2);
  final String total = vb.toStringAsFixed(2);
  return 'V_b $total kN over $n frame(s) resisting in this direction, '
      'equal shares: $share kN per frame';
}

/// The lateral load one footing carries, in kN: the building's design base
/// shear, divided by the frames that resist in that direction, divided by the
/// columns one frame stands on.
///
/// Null when any link in the chain is not stated. A fraction of the base shear
/// that goes missing between the analysis and the footing leaves a footing
/// designed on a load nobody declared, and no single check on that footing can
/// see it: the numbers all agree with each other, they just agree on the wrong
/// total.
double? footingHorizontalKN(
  Project project, {
  required int? columnsInFrame,
}) {
  final double? perFrame = frameLateralLoadKN(project);
  if (perFrame == null || columnsInFrame == null || columnsInFrame < 1) {
    return null;
  }
  return perFrame / columnsInFrame;
}

/// The whole division, kept so it can be checked instead of trusted.
///
/// [conservationKN] is the arithmetic check the parent asked for: the share
/// times the frames must be the base shear, and the footing's share times the
/// frames times the columns must be the same number. It is zero by
/// construction, which is the point - it is here so that a later change that
/// makes it stop being zero fails a test instead of shipping a footing that
/// carries 70 % of the earthquake.
class LateralPath {
  const LateralPath({
    required this.baseShearKN,
    required this.framesInDirection,
    required this.columnsInFrame,
  });

  final double baseShearKN;
  final int framesInDirection;
  final int columnsInFrame;

  double get perFrameKN => baseShearKN / framesInDirection;
  double get perFootingKN => perFrameKN / columnsInFrame;

  /// What the shares add up to against what the analysis produced, in kN.
  double get conservationKN =>
      perFrameKN * framesInDirection - baseShearKN;

  /// The same check taken the other way: every footing's share, all of them,
  /// against the base shear.
  double get footingConservationKN =>
      perFootingKN * framesInDirection * columnsInFrame - baseShearKN;
}

/// The path for this project, or null when a link is not stated.
LateralPath? lateralPathOf(Project project, {required int? columnsInFrame}) {
  final double? vb = designBaseShearKNOf(project);
  final int? frames = framesInDirectionOf(project);
  if (vb == null || frames == null || columnsInFrame == null) return null;
  if (columnsInFrame < 1) return null;
  return LateralPath(
    baseShearKN: vb,
    framesInDirection: frames,
    columnsInFrame: columnsInFrame,
  );
}
