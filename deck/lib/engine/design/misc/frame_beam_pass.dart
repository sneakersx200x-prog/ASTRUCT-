// The frame and the beams, one loop.
//
// The frame is built from the widths the model starts with. The beam design
// then reaches its own width - the design widens the web to 0.30 h, its own
// existing floor, and a line that starts at 250 is built at 300 - and the frame
// that carried that line's moments was solved on the 250. One pass leaves every
// widened line designed on the moments of a section that is not built.
//
// This closes that loop: solve, design, compare the widths, solve again, until
// the widths stop moving. The number of passes is a constant in this file, not
// a hope: a model that has not settled by [kBeamFrameWidthPassCap] is refused
// by name ([kFrameWidthNotConverged]) rather than handed the last pass's
// numbers. A design of a section the frame was not solved on is the defect this
// loop exists to remove, and stopping early would put it back.
import '../../results/lateral_cases.dart';
import '../../input/project/project_inputs.dart';
import '../loads/beam_loads.dart';
import '../model/building_model.dart';
import 'frame3_for_model.dart';

/// How many width passes a building gets before the design refuses.
///
/// Four, because the width is a step function of the depth (0.30 h) and the
/// depth is an input, not an output of this loop: a building settles in two
/// passes when it settles at all, and the third and fourth are there for a
/// building whose moments move a line across the floor and back.
const int kBeamFrameWidthPassCap = 4;

/// The refusal key for a building whose widths did not stop moving.
const String kFrameWidthNotConverged = 'beams.frame_not_converged';

/// What the loop reached: the widths it solved with, the envelope of that
/// solve, and the designs made on it.
class FrameBeamPass {
  const FrameBeamPass({
    required this.passes,
    required this.converged,
    required this.widthsMm,
    required this.envelope,
    required this.designs,
    this.refusalKey,
  });

  /// How many passes were run. One is the single pass this loop replaced.
  final int passes;

  /// Whether the last pass's widths are the widths its own designs reached.
  final bool converged;

  /// The width each line was solved with, mm, by line name.
  final Map<String, int> widthsMm;

  /// The envelope solved with [widthsMm].
  final Frame3Envelope envelope;

  /// Each line's design, made on its own moment from [envelope]. A line the
  /// engine refused is absent rather than present with a zero.
  final Map<String, BeamLineDesign> designs;

  /// [kFrameWidthNotConverged] when the widths did not settle, null otherwise.
  final String? refusalKey;

  /// The moment the envelope put on one line, kN.m, or null when the line has
  /// no beam member in the frame.
  double? momentFor(String lineName) {
    double? worst;
    for (final BeamEnvelopeMoment b in envelope.beamMoments) {
      if (!b.label.startsWith('B:')) continue;
      final int at = b.label.indexOf('@');
      if (at < 0) continue;
      if (b.label.substring(2, at) != lineName) continue;
      if (worst == null || b.maxMomentKNm > worst) worst = b.maxMomentKNm;
    }
    return worst;
  }
}

/// Solve the frame, design every line on its own frame moment, and repeat on
/// the widths the design reached until they stop moving.
///
/// [fcuMpa] is required for the reason [frame3Envelope] requires it: a frame
/// solved on a grade nobody gave is another building's frame.
///
/// [maxPasses] is the cap. It is not meant to be tuned at a call site: the
/// default is the code's own [kBeamFrameWidthPassCap], and a caller that passes
/// fewer is asking for the single-pass design this loop replaced - which the
/// result names as a refusal, not as a design.
///
/// [startWidthsMm] is where the loop starts. Absent, it starts at the model's
/// per-line width, then at its one width for the building.
///
/// [widthOf] exists so a test can drive the loop with a width that never
/// settles and see it stop at the cap; a caller leaves it null, and the width
/// is the one the design reached.
/// Every beam line designed on the frame envelope, or on gravity alone when the
/// project has not entered the grades.
///
/// This is the door a page uses. `designBeamLineWithLoads(model, line)` on its
/// own designs on the gravity envelope and nothing else: it has no frame, so a
/// beam standing in a building under wind or seismic was sized as if it were not
/// there. `designBeamsOnFrame` does the whole model at once, which is also why
/// this returns a map: the frame is solved once for the building, not once per
/// line.
///
/// A model with no grade gets the gravity design and the page says which of the
/// two it is showing - `frameBeamMomentKNm` is null there, and the row prints
/// The designs every consumer reads: the model's own grades and the project's
/// lateral cases, solved once.
///
/// The page, the schedule, the beam plates and the bar rows are four doors onto
/// one beam. Each used to design the line itself, and they disagreed - the plate
/// printed three bars where the schedule cut four on the same line. This is the
/// one door they all go through, so the sheet and the bill cannot be two
/// documents about two different beams.
Map<String, BeamLineDesign> beamDesignsForModel(
  BuildingModel model, {
  /// The cases the caller is showing. Omitted, the project's own are read - and
  /// a caller that shows a case the project does not hold passes it here, so
  /// the sheet and the bill are designed on the same one.
  List<LateralCase>? lateralCases,
}) {
  final MaterialsReadiness grades = materialsReadiness(model.inputs);
  final List<LateralCase> cases =
      lateralCases ?? lateralCasesOf(model.inputs.project, model: model).cases;
  return beamDesignsFor(
    model,
    fcu: grades.fcu,
    fy: grades.fy,
    lateralCases: cases,
  );
}

/// How many times a whole frame has been solved for the beam lines.
///
/// The beams page solved the frame inside its own `build`, so it solved it
/// again on every scroll and every tap: 287-301 ms a time on the reference
/// building. This counter is how a guard proves the solve happens once per
/// building state and not once per frame drawn.
int beamDesignsRuns = 0;

/// the gravity envelope's moment alone.
Map<String, BeamLineDesign> beamDesignsFor(
  BuildingModel model, {
  required double? fcu,
  double? fy,
  List<LateralCase> lateralCases = const <LateralCase>[],
}) {
  beamDesignsRuns++;
  // A line the engine cannot design has no load to give the frame, and the
  // frame refuses to solve without it - rightly, because columns alone are not
  // the building and their reactions are not its reactions. The reading still
  // has to open: a project whose beams are not designed yet shows what was
  // designed and marks the beams as waiting, and it does that from the
  // refusals this path returns per line. Asking the frame for a design it
  // cannot give turns a page that should say "not yet" into an exception.
  final bool everyLineDesignable = model.beamLines.every(
    (BeamLine l) =>
        designBeamLineWithLoads(model, l, fcu: fcu, fy: fy) != null,
  );
  if (fcu == null || fcu <= 0 || !everyLineDesignable) {
    final out = <String, BeamLineDesign>{};
    for (final BeamLine l in model.beamLines) {
      final BeamLineDesign? d = designBeamLineWithLoads(model, l, fcu: fcu, fy: fy);
      if (d != null) out[l.name] = d;
    }
    return out;
  }
  return designBeamsOnFrame(
    model,
    fcuMpa: fcu,
    fy: fy,
    lateralCases: lateralCases,
  ).designs;
}

FrameBeamPass designBeamsOnFrame(
  BuildingModel model, {
  required double fcuMpa,
  double? fy,
  int maxPasses = kBeamFrameWidthPassCap,
  Map<String, int>? startWidthsMm,
  int Function(BeamLineDesign design)? widthOf,

  /// The lateral cases the frame is solved under, passed through to
  /// [frame3Envelope]. Empty is "nobody applied them", and then the moments
  /// are gravity's alone - named at the call site, not assumed here.
  List<LateralCase> lateralCases = const <LateralCase>[],
}) {
  final List<BeamLine> lines = model.beamLines;
  var widths = <String, int>{
    for (final BeamLine l in lines)
      l.name: startWidthsMm?[l.name] ?? model.beamWidthMm.round(),
  };

  var passes = 0;
  Frame3Envelope? envelope;
  var designs = <String, BeamLineDesign>{};

  while (passes < maxPasses) {
    passes++;
    envelope = frame3Envelope(
      model,
      fcuMpa: fcuMpa,
      // The frame designs each line before it solves it, and a line it cannot
      // design is dropped - and the frame refuses rather than solve a building
      // without it. Without the grade the lines are designed on, every line is
      // undesignable and the refusal names all of them, which reads as "the
      // beams are missing" when the truth is "nobody told the frame the
      // concrete".
      fcuForBeams: fcuMpa,
      fyForBeams: fy,
      beamWidthMmByLine: widths,
      lateralCases: lateralCases,
    );
    final moments = <String, double>{};
    for (final BeamEnvelopeMoment b in envelope.beamMoments) {
      if (!b.label.startsWith('B:')) continue;
      final int at = b.label.indexOf('@');
      if (at < 0) continue;
      final String name = b.label.substring(2, at);
      final double? prev = moments[name];
      if (prev == null || b.maxMomentKNm > prev) moments[name] = b.maxMomentKNm;
    }

    designs = <String, BeamLineDesign>{};
    final next = <String, int>{};
    for (final BeamLine l in lines) {
      final BeamLineDesign? d = designBeamLineWithLoads(
        model,
        l,
        frameBeamMomentKNm: moments[l.name],
        fcu: fcuMpa,
        fy: fy,
      );
      if (d == null) continue;
      designs[l.name] = d;
      next[l.name] = widthOf == null ? d.design.widthMm.round() : widthOf(d);
    }

    final bool settled = next.length == widths.length &&
        next.entries.every((MapEntry<String, int> e) => widths[e.key] == e.value);
    if (settled) {
      return FrameBeamPass(
        passes: passes,
        converged: true,
        widthsMm: widths,
        envelope: envelope,
        designs: designs,
      );
    }
    widths = next;
  }

  return FrameBeamPass(
    passes: passes,
    converged: false,
    widthsMm: widths,
    envelope: envelope!,
    designs: designs,
    refusalKey: kFrameWidthNotConverged,
  );
}
