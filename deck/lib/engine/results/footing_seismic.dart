// The seismic numbers a footing set needs, from the project's own run.
//
// The footing's equilibrium checks take 0.90 D - Ev (8-8-2-4, p.152), and the
// two inputs they need are the vertical action Ev and the building use the
// combination's alpha depends on. Both come from the project's own seismic
// input and its own run - the same run the seismic page prints - and neither is
// recomputed here. A second calculation of Ev is a second answer to one
// question, and the frame and the footing would disagree about the building.
//
// The read path is [seismicReportOf], which already turns the project's blob
// into a SeismicReport or into a named refusal.

import '../design/seismic/seismic_engine.dart';
import '../input/project/project.dart';
import '../input/project/seismic_project.dart';
import 'seismic_base_shear.dart';
import '../../engine/input/project/storage_keys.dart';

/// What the footings take from the seismic design: Ev, the use, and the base
/// shear they were formed against, so a footing row can print where its number
/// came from.
class FootingSeismic {
  const FootingSeismic({
    required this.evKN,
    required this.use,
    this.storeyCount,
    this.designBaseShearKN,
    this.frictionCoefficient,
    this.requiredSlidingFactor,
    this.requiredOverturningFactor,
    this.reason,
  });

  /// The vertical seismic action at T1, kN, positive upward: table (8-5) p.124,
  /// the force [StabilityCheck.axialMinKN] takes off 0.90 D. Null when the run
  /// could not form it, and then the footing's axial is not computed.
  final double? evKN;

  /// The building use the combination's alpha depends on (203 3-5, p.3-3).
  final BuildingUse? use;

  /// How many storeys the seismic input describes, from its own storey table.
  ///
  /// Ev is built from that table, and the footing set is built from the model's
  /// columns. When the two disagree about how tall the building is, Ev is the
  /// vertical action of a building the footings do not stand under: nothing in
  /// the set looks wrong, and every row shares the wrong number correctly.
  /// [footingsForModel] compares this count with the model's own and refuses.
  /// Null when the project holds no readable input, and a count nobody recorded
  /// is not compared against anything.
  final int? storeyCount;

  /// The design base shear the run produced, kN, after the P-Delta
  /// amplification. Carried so the footing and the frame are known to stand on
  /// one run.
  final double? designBaseShearKN;

  /// The soil-to-concrete friction the engineer stated for this project, and
  /// the two factors the equilibrium is required to hold. All three are the
  /// project's own numbers from the seismic page: the engine prints them beside
  /// the check and does not carry a default of its own, because a friction
  /// coefficient nobody stated is a verdict on a soil nobody looked at.
  final double? frictionCoefficient;
  final double? requiredSlidingFactor;
  final double? requiredOverturningFactor;

  /// Why there is no Ev, in the run's own words. Null when there is one.
  final String? reason;

  bool get hasEv => evKN != null;
}

/// The footing's seismic numbers from the project, or null when the project
/// carries no seismic input at all.
///
/// Null and a refusal are different answers: null is "the engineer never
/// entered the seismic page for this project", and a [FootingSeismic] with a
/// null Ev and a reason is "the page was filled and the run stopped". The
/// footing says which, and neither is a zero.
FootingSeismic? footingSeismicOf(Project project) {
  final SeismicReport? report = seismicReportOf(project);
  if (report == null) return null;
  final SeismicInput? input = decodeSeismicInput(
    project.get<String>(StorageKey.seismicInput),
  );
  final SeismicValues? values = report.values;
  return FootingSeismic(
    evKN: values?.stability?.verticalForceKN,
    use: input?.use,
    storeyCount: input?.storeys.length,
    designBaseShearKN: values?.designBaseShearKN,
    frictionCoefficient: input?.frictionCoefficient,
    requiredSlidingFactor: input?.requiredSlidingFactor,
    requiredOverturningFactor: input?.requiredOverturningFactor,
    reason: values == null
        ? (report.notes.isEmpty
              ? 'the seismic run produced no values'
              : report.notes.first.en ?? report.notes.first.ar)
        : null,
  );
}
