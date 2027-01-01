// The slab, read off the project.
//
// One reader for the slab's inputs, so the screen that writes them and the
// sheet that prints the design cannot disagree: the sheet calls this, and the
// screen writes the same keys. A field the engine needs and the project does
// not hold is named in [missing] rather than filled with a default - a slab
// designed on a span nobody entered is a slab of another building.
import '../covers/cover_table.dart' show CoverColumn, designCoverOrNull;
import '../covers/durability_table.dart' show projectDurabilityCondition;
import 'crack_section.dart';
import 'project.dart';
import 'project_inputs.dart' show ProjectInputs, designFireMm;

/// The module the slab's own inputs are stored under.
const String kSlabModule = 'slab';

/// The keys, in one place, so the screen's fields and this reader are the same
/// list rather than two lists that happen to agree today.
class SlabKeys {
  const SlabKeys._();

  static const String shortContinuity = 'shortContinuity';
  static const String longContinuity = 'longContinuity';
  static const String fcu = 'fcu';
  static const String fy = 'fy';
  static const String cover = 'cover';
  static const String barDia = 'barDia';
  static const String thickness = 'thickness';
  static const String deadLoad = 'wDead';
  static const String liveLoad = 'wLive';

  /// The part of the live load that stays on the panel, 0 to 1. The code leaves
  /// it to the designer, so it has no default: absent is "not entered", and the
  /// deflection's after-finishes part is then not computed.
  static const String sustainedLiveFraction = 'sustainedLiveFraction';
}

/// What the project holds for one slab panel.
class SlabFromProject {
  const SlabFromProject({
    required this.shortContinuity,
    required this.longContinuity,
    required this.continuityStated,
    required this.fcu,
    required this.fy,
    required this.coverMm,
    required this.barMm,
    required this.wDeadKnm2,
    required this.wLiveKnm2,
    this.sustainedLiveFraction,
    this.thicknessMm,
  });

  /// How many edges are continuous, in each direction. Zero is a real answer -
  /// a simply supported panel - but only when the engineer said so. The number
  /// below cannot tell "he typed 0" from "he typed nothing", so
  /// [continuityStated] carries that difference and [missing] reports it.
  final int shortContinuity;
  final int longContinuity;

  /// Whether the project holds the continuous-edge counts at all.
  final bool continuityStated;
  final double? fcu;
  final double? fy;
  final double? coverMm;
  final double? barMm;
  final double? wDeadKnm2;
  final double? wLiveKnm2;

  /// The part of the live load that stays on the panel, 0 to 1, or null when it
  /// is not entered. A panel without it is still designed; its deflection says
  /// which part it could not compute.
  final double? sustainedLiveFraction;

  /// The thickness the engineer entered, if any. Not a gap when it is absent:
  /// the engine sizes one and says so. When it is there the design uses it,
  /// because a sheet that prints a thickness the engineer did not choose is a
  /// sheet he has to correct by hand.
  final double? thicknessMm;

  /// The inputs the design needs and the project does not hold, in words.
  ///
  /// The continuity is on this list when it was never entered. A panel with no
  /// continuous edge is a real panel and 0 is its number - but only once the
  /// engineer has said so. The continuity decides the top steel over the
  /// support: a continuous panel designed as simply supported carries no
  /// hogging steel at all, which is a design with a piece missing, not a
  /// conservative one.
  List<String> get missing => <String>[
    if (!continuityStated)
      'the continuous edges on each side (0, 1 or 2 each way; they decide the '
          'top steel over the support)',
    if (fcu == null) 'the concrete grade',
    if (fy == null) 'the steel grade',
    if (coverMm == null) 'the clear cover',
    if (barMm == null) 'the bar diameter',
    if (wDeadKnm2 == null) 'the dead part of the load',
    if (wLiveKnm2 == null) 'the live part of the load',
  ];
}

/// Read the slab's inputs off the project.
SlabFromProject slabFromProject(Project? project) {
  double? num(String key) => project?.maybeNumber(kSlabModule, key);
  int edges(String key) {
    final double? v = num(key);
    if (v == null) return 0;
    return v.round().clamp(0, 2);
  }

  return SlabFromProject(
    shortContinuity: edges(SlabKeys.shortContinuity),
    longContinuity: edges(SlabKeys.longContinuity),
    continuityStated: num(SlabKeys.shortContinuity) != null &&
        num(SlabKeys.longContinuity) != null,
    fcu: num(SlabKeys.fcu),
    fy: num(SlabKeys.fy),
    // The slab's cover: the typed number raised to جدول (٤-١٣) ص.٤-٧٢ in the
    // walls-and-solid-slabs column for the project's section. A solid slab is
    // the member that column names, and the typed 20 or 25 mm alone is a cover
    // the table allows for some sections and not others.
    coverMm: switch (project?.maybeNumber('cover', 'slab')) {
      null => null,
      final double typed => designCoverOrNull(
        typedMm: typed,
        section: projectExposureSection(project),
        column: CoverColumn.wallsAndSolidSlabs,
        fcu: num(SlabKeys.fcu) ?? 0,
        largestBarMm: num(SlabKeys.barDia) ?? 0,
        fireMm: designFireMm(ProjectInputs(project: project), 'slab'),
        // The environment's own table, the floor the cover card has always
        // taken and this read never did: a slab under a condition asking 35
        // was designed on the fire clause's 30.
        durabilityMm: projectDurabilityCondition(project)?.coverMm(
          prestressed:
              project?.value<String>('cover', 'prestressed') == 'yes' ||
              project?.value<String>('cover', 'prestressed') == 'true',
        ) ??
            0,
      )?.mm,
    },
    barMm: num(SlabKeys.barDia),
    wDeadKnm2: num(SlabKeys.deadLoad),
    wLiveKnm2: num(SlabKeys.liveLoad),
    sustainedLiveFraction: num(SlabKeys.sustainedLiveFraction),
    thicknessMm: num(SlabKeys.thickness),
  );
}
