// The slab, read off the project.
//
// One reader for the slab's inputs, so the screen that writes them and the
// sheet that prints the design cannot disagree: the sheet calls this, and the
// screen writes the same keys. A field the engine needs and the project does
// not hold is named in [missing] rather than filled with a default - a slab
// designed on a span nobody entered is a slab of another building.
import 'project.dart';

/// The module the slab's own inputs are stored under.
const String kSlabModule = 'slab';

/// The keys, in one place, so the screen's fields and this reader are the same
/// list rather than two lists that happen to agree today.
class SlabKeys {
  const SlabKeys._();

  static const String span = 'spanM';
  static const String otherSpan = 'otherSpanM';
  static const String wu = 'wu';
  static const String shortContinuity = 'shortContinuity';
  static const String longContinuity = 'longContinuity';
  static const String fcu = 'fcu';
  static const String fy = 'fy';
  static const String cover = 'cover';
  static const String barDia = 'barDia';
  static const String thickness = 'thickness';
  static const String deadLoad = 'wDead';
  static const String liveLoad = 'wLive';

  /// بند ٩'s top mesh, as the engineer calls it. Optional: a slab with no mesh
  /// called is a real slab, and a blank field is not a zero-diameter bar.
  /// بند ٨'s second condition: whether the slab is cast monolithically with its
  /// beams. Not stated is false - the reduction is a permission, and a
  /// permission nobody granted is not taken.
  static const String monolithic = 'monolithic';

  static const String topMeshDia = 'topMeshDia';
  static const String topMeshSpacing = 'topMeshSpacing';
}

/// What the project holds for one slab panel.
class SlabFromProject {
  const SlabFromProject({
    required this.spanM,
    required this.otherSpanM,
    required this.wuKnm2,
    required this.shortContinuity,
    required this.longContinuity,
    required this.fcu,
    required this.fy,
    required this.coverMm,
    required this.barMm,
    required this.wDeadKnm2,
    required this.wLiveKnm2,
    this.thicknessMm,
    this.monolithic = false,
    this.topMeshDiaMm,
    this.topMeshSpacingMm,
  });

  final double? spanM;
  final double? otherSpanM;
  final double? wuKnm2;
  final int shortContinuity;
  final int longContinuity;
  final double? fcu;
  final double? fy;
  final double? coverMm;
  final double? barMm;
  final double? wDeadKnm2;
  final double? wLiveKnm2;

  /// The thickness the engineer entered, if any. Not a gap when it is absent:
  /// the engine sizes one and says so. When it is there the design uses it,
  /// because a sheet that prints a thickness the engineer did not choose is a
  /// sheet he has to correct by hand.
  final double? thicknessMm;

  /// The top mesh the engineer called: a diameter and a spacing, either of
  /// which may be absent. Absent is absent - the plate prints a dash and the
  /// verdict answers cannotBeChecked, never a zero.
  /// Cast monolithically with its beams, as the project states it. False when
  /// the project does not say: the full negative moment is the safe direction.
  final bool monolithic;

  final double? topMeshDiaMm;
  final double? topMeshSpacingMm;

  /// The inputs the design needs and the project does not hold, in words.
  ///
  /// The continuity is not on this list: a panel with no continuous edge is a
  /// real panel, and 0 is its number, not a value nobody entered.
  List<String> get missing => <String>[
    if (spanM == null) 'the short span',
    if (otherSpanM == null) 'the long span',
    if (wuKnm2 == null) 'the design load',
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
    spanM: num(SlabKeys.span),
    otherSpanM: num(SlabKeys.otherSpan),
    wuKnm2: num(SlabKeys.wu),
    shortContinuity: edges(SlabKeys.shortContinuity),
    longContinuity: edges(SlabKeys.longContinuity),
    fcu: num(SlabKeys.fcu),
    fy: num(SlabKeys.fy),
    coverMm: num(SlabKeys.cover),
    barMm: num(SlabKeys.barDia),
    wDeadKnm2: num(SlabKeys.deadLoad),
    wLiveKnm2: num(SlabKeys.liveLoad),
    thicknessMm: num(SlabKeys.thickness),
    monolithic: project?.value<String>(kSlabModule, SlabKeys.monolithic) == 'true',
    topMeshDiaMm: num(SlabKeys.topMeshDia),
    topMeshSpacingMm: num(SlabKeys.topMeshSpacing),
  );
}
