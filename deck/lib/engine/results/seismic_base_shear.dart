// The base shear, from the project to a number the frame can use.
//
// The read path from the project's own seismic blob to a value had no caller:
// `decodeSeismicInput` was written and nothing in lib called it, which is a read
// path nobody reads. This file is its first caller, and it is in `results`
// because it runs a design engine: an input file may not import one.
import '../design/seismic/seismic_engine.dart';
import '../design/model/building_model.dart';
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
int? framesInDirectionOf(Project project, {required bool alongX}) {
  final Map<String, dynamic>? m = project.modules[kSeismicModule];
  Object? v = m?[alongX ? kFramesInDirectionXKey : kFramesInDirectionYKey];
  // A project saved before the split carries one number for both directions.
  // It stands for both - the engineer stated one count and the app does not get
  // to decide which direction he meant - and the row says what each direction
  // then has against its own grid.
  v ??= m?[kFramesInDirectionKey];
  final int? n = v is num ? v.toInt() : int.tryParse('$v');
  if (n == null || n < 1) return null;
  return n;
}

/// Stores the count. It is a value the engineer enters, so it is written the
/// way the seismic input is: one key, no default beside it.
void setFramesInDirection(Project project, int? count, {required bool alongX}) {
  final Map<String, dynamic> m =
      project.modules[kSeismicModule] ?? <String, dynamic>{};
  final String key = alongX ? kFramesInDirectionXKey : kFramesInDirectionYKey;
  if (count == null || count < 1) {
    m.remove(key);
  } else {
    m[key] = count;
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
double? frameLateralLoadKN(Project project, {required bool alongX}) {
  final double? vb = designBaseShearKNOf(project);
  final int? n = framesInDirectionOf(project, alongX: alongX);
  if (vb == null || n == null) return null;
  return vb / n;
}

/// The sentence the result prints for the division, or null when there is no
/// division to print.
///
/// Equal distribution among identical frames is the assumption, and it is said
/// out loud here rather than implied by a bare quotient.
String? lateralShareStep(Project project, {required bool alongX}) {
  final double? vb = designBaseShearKNOf(project);
  final int? n = framesInDirectionOf(project, alongX: alongX);
  if (vb == null || n == null) return null;
  final String share = (vb / n).toStringAsFixed(2);
  final String total = vb.toStringAsFixed(2);
  return 'V_b $total kN over $n frame(s) resisting in this direction, '
      'equal shares: $share kN per frame';
}

/// The lines of columns the building's own grid has, and how many columns a
/// frame on one line stands on.
///
/// Read from the model and not from the number the engineer typed. A check that
/// multiplies back the divisor it was handed cannot fail - it is the same
/// arithmetic twice - so the counts a share is checked against come from the
/// grid, and the engineer's count is checked against them.
class GridLines {
  const GridLines({
    required this.framesAlongX,
    required this.columnsPerFrameAlongX,
    required this.framesAlongY,
    required this.columnsPerFrameAlongY,
  });

  /// A frame running along X stands on the lines drawn perpendicular to X, so
  /// the number of such frames is the count of Y lines, and the columns it
  /// stands on are the X lines.
  final int framesAlongX;
  final int columnsPerFrameAlongX;
  final int framesAlongY;
  final int columnsPerFrameAlongY;
}

/// The grid's counts, or null when the model has no spans.
GridLines? gridLinesOf(BuildingModel model) {
  if (model.xSpans.isEmpty || model.ySpans.isEmpty) return null;
  return GridLines(
    framesAlongX: model.ySpans.length + 1,
    columnsPerFrameAlongX: model.xSpans.length + 1,
    framesAlongY: model.xSpans.length + 1,
    columnsPerFrameAlongY: model.ySpans.length + 1,
  );
}

/// The lateral load one footing carries, in kN: the building's design base
/// shear, divided by the frames that resist in that direction, divided by the
/// footings one frame stands on.
///
/// NOT WIRED, and not to be wired as it stands. The equal share this function
/// forms is rejected by the code: ECP 201-2012 8-7-3-2-3 item 5, p.137 -
/// «توزع القوى الأفقية ... على عناصر مقاومة الأحمال الأفقية حسب جساءتها
/// الفعلية» - distributes the storey forces by the elements' actual stiffness,
/// and 8-7-3-2-4, p.138-139 adds the torsional amplification
/// d = 1.0 + 0.6 (x / L_e), with both signs and the same sign at every storey.
/// An equal share drops the torsion entirely, so it is not the conservative
/// choice: it is on the unsafe side, up to 1.6 at the edge of the plan. The
/// per-frame force the footing needs comes from the frame analysis, which
/// distributes by stiffness; until that is wired, the footing's sliding and
/// overturning rows are NOT COMPUTED and name the two clauses.
///
/// Null when any link is not stated, and null when the stated counts do not fit
/// the grid: a stated count larger than the lines the building has is not a
/// number to divide by, it is a contradiction.
double? footingHorizontalKN(
  Project project, {
  required int? footingsInFrame,
  required GridLines? grid,
  required bool alongX,
}) {
  final LateralPath? path = lateralPathOf(
    project,
    footingsInFrame: footingsInFrame,
    grid: grid,
    alongX: alongX,
  );
  return path?.perFootingKN;
}

/// The whole division, with the counts it was checked against.
///
/// The share is V_b over the engineer's count. The engineer's count is checked
/// against the grid: more frames than the building has lines is refused, and
/// fewer is an assumption the sheet prints as a number of lines that are not
/// counted as resisting.
class LateralPath {
  const LateralPath({
    required this.baseShearKN,
    required this.perFrameKN,
    required this.framesInDirection,
    required this.footingsInFrame,
    required this.gridFrames,
    required this.gridFootings,
  });

  final double baseShearKN;

  /// What one resisting frame carries. Passed in and not recomputed here: the
  /// check below is worth having only because this number can arrive from a
  /// divisor other than the one it is checked against.
  final double perFrameKN;

  /// The engineer's count of resisting frames, which is the divisor.
  final int framesInDirection;

  /// The footings one frame stands on, from the footings on that line.
  final int footingsInFrame;

  /// What the building's grid has.
  final int gridFrames;
  final int gridFootings;

  double get perFootingKN => perFrameKN / footingsInFrame;

  /// Every line in the model, the resisting ones carrying their share and the
  /// rest carrying nothing. A line outside the lateral system carries zero
  /// lateral load - that is what not being part of the system means - so the
  /// zero is a stated result and not a residual.
  List<double> get shares =>
      <double>[for (int i = 0; i < gridFrames; i++) i < framesInDirection ? perFrameKN : 0];

  double get sumOfSharesKN => shares.fold(0.0, (double a, double b) => a + b);

  /// The check that can fail: the shares, over every line, must be the base
  /// shear. Divide V_b by the grid's five lines while the engineer said three
  /// and each of the three gets V_b/5 - two fifths of the earthquake is
  /// unaccounted for, and this is the line that says so.
  bool get sharesSumToBaseShear =>
      (sumOfSharesKN - baseShearKN).abs() < 1e-9;

  /// The lines the engineer did not count as resisting: an assumption the
  /// sheet prints as a count, not a load.
  int get framesNotResisting => gridFrames - framesInDirection;

  /// True when the stated counts fit inside what the building has.
  bool get fitsGrid =>
      framesInDirection <= gridFrames &&
      footingsInFrame <= gridFootings &&
      framesInDirection >= 1 &&
      footingsInFrame >= 1;

  /// The path is usable only when all three hold: the counts fit the grid, the
  /// shares add up, and there is a number to divide by.
  bool get usable => fitsGrid && sharesSumToBaseShear;
}

/// The building's grid, in the counts a lateral check divides by.
///
/// A frame running in X lies along an X line and stands on the columns of that
/// line, so the number of such frames is the number of Y lines, and each of
/// them carries one column per X line. The two directions swap the two counts,
/// which is why a single number could never stand for both: a building can be
/// braced in one direction and not the other.
class LateralGrid {
  const LateralGrid({
    required this.framesAlongX,
    required this.framesAlongY,
    required this.columnsPerFrameAlongX,
    required this.columnsPerFrameAlongY,
  });

  final int framesAlongX, framesAlongY;
  final int columnsPerFrameAlongX, columnsPerFrameAlongY;
}

/// The grid the building draws, read from the model's spans: n spans are n + 1
/// lines, and a line with one column is not a frame.
LateralGrid lateralGridOf(BuildingModel model) => LateralGrid(
  framesAlongX: model.ySpans.length + 1,
  framesAlongY: model.xSpans.length + 1,
  columnsPerFrameAlongX: model.xSpans.length + 1,
  columnsPerFrameAlongY: model.ySpans.length + 1,
);

/// The path for this project, or null when a link is not stated or the counts
/// do not fit the grid.
LateralPath? lateralPathOf(
  Project project, {
  required int? footingsInFrame,
  required GridLines? grid,
  required bool alongX,
}) {
  final double? vb = designBaseShearKNOf(project);
  final int? frames = framesInDirectionOf(project, alongX: alongX);
  if (vb == null || frames == null || footingsInFrame == null) return null;
  if (grid == null) return null;
  final LateralPath path = LateralPath(
    baseShearKN: vb,
    perFrameKN: vb / frames,
    framesInDirection: frames,
    footingsInFrame: footingsInFrame,
    gridFrames: alongX ? grid.framesAlongX : grid.framesAlongY,
    gridFootings: alongX
        ? grid.columnsPerFrameAlongX
        : grid.columnsPerFrameAlongY,
  );
  return path.usable ? path : null;
}
