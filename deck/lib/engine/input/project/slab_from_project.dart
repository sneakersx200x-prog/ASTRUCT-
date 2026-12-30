// The slab, read off the project.
//
// One reader for the slab's inputs, so the screen that writes them and the
// sheet that prints the design cannot disagree: the sheet calls this, and the
// screen writes the same keys. A field the engine needs and the project does
// not hold is named in [missing] rather than filled with a default - a slab
// designed on a span nobody entered is a slab of another building.
import '../covers/cover_table.dart' show CoverColumn, designCover;
import 'crack_section.dart';
import 'project.dart';
import '../../../engine/input/project/storage_keys.dart';
import 'project_inputs.dart' show ProjectInputs, designFireMm;

/// The module the slab's own inputs are stored under.
const String kSlabModule = 'slab';

/// The keys, in one place, so the screen's fields and this reader are the same
/// list rather than two lists that happen to agree today.
class SlabKeys {
  const SlabKeys._();

  static const StorageKey shortContinuity = StorageKey.slabShortContinuity;
  static const StorageKey longContinuity = StorageKey.slabLongContinuity;
  static const StorageKey fcu = StorageKey.slabFcu;
  static const StorageKey fy = StorageKey.slabFy;
  static const StorageKey cover = StorageKey.slabCover;
  static const StorageKey barDia = StorageKey.slabBarDia;
  static const StorageKey thickness = StorageKey.slabThickness;
  static const StorageKey deadLoad = StorageKey.slabWDead;
  static const StorageKey liveLoad = StorageKey.slabWLive;

  /// The part of the live load that stays on the panel, 0 to 1. The code leaves
  /// it to the designer, so it has no default: absent is "not entered", and the
  /// deflection's after-finishes part is then not computed.
  static const StorageKey sustainedLiveFraction = StorageKey.slabSustainedLiveFraction;
}

/// What the project holds for one slab panel.
class SlabFromProject {
  const SlabFromProject({
    required this.shortContinuity,
    required this.longContinuity,
    required this.fcu,
    required this.fy,
    required this.coverMm,
    required this.barMm,
    required this.wDeadKnm2,
    required this.wLiveKnm2,
    this.sustainedLiveFraction,
    this.thicknessMm,
  });

  final int shortContinuity;
  final int longContinuity;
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
  /// The continuity is not on this list: a panel with no continuous edge is a
  /// real panel, and 0 is its number, not a value nobody entered.
  List<String> get missing => <String>[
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
  double? num(StorageKey key) => project?.numberAt(key);
  int edges(StorageKey key) {
    final double? v = num(key);
    if (v == null) return 0;
    return v.round().clamp(0, 2);
  }

  return SlabFromProject(
    shortContinuity: edges(SlabKeys.shortContinuity),
    longContinuity: edges(SlabKeys.longContinuity),
    fcu: num(SlabKeys.fcu),
    fy: num(SlabKeys.fy),
    // The slab's cover: the typed number raised to جدول (٤-١٣) ص.٤-٧٢ in the
    // walls-and-solid-slabs column for the project's section. A solid slab is
    // the member that column names, and the typed 20 or 25 mm alone is a cover
    // the table allows for some sections and not others.
    coverMm: switch (project?.numberAt(StorageKey.coverSlab)) {
      null => null,
      final double typed => designCover(
        typedMm: typed,
        section: projectExposureSection(project),
        column: CoverColumn.wallsAndSolidSlabs,
        fcu: num(SlabKeys.fcu) ?? 0,
        largestBarMm: num(SlabKeys.barDia) ?? 0,
        fireMm: designFireMm(ProjectInputs(project: project), 'slab'),
      ).mm,
    },
    barMm: num(SlabKeys.barDia),
    wDeadKnm2: num(SlabKeys.deadLoad),
    wLiveKnm2: num(SlabKeys.liveLoad),
    sustainedLiveFraction: num(SlabKeys.sustainedLiveFraction),
    thicknessMm: num(SlabKeys.thickness),
  );
}
