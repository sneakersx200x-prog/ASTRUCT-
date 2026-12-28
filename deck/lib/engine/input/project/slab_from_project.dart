// The slab, read off the project.
//
// One reader for the slab's inputs, so the screen that writes them and the
// sheet that prints the design cannot disagree: the sheet calls this, and the
// screen writes the same keys. A field the engine needs and the project does
// not hold is named in [missing] rather than filled with a default - a slab
// designed on a span nobody entered is a slab of another building.
import '../../design/slab/slab_two_way.dart';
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

  /// The panel's design, or null with [missing] saying why.
  ///
  /// [shortContinuity] and [longContinuity] let a caller that can read the
  /// panel's edges off the floor - the page, when the model has the panels
  /// beside it - design on those instead of the stored count. The stored count
  /// is the fallback, not a default: a panel with no continuous edge is a real
  /// panel and 0 is its number.
  TwoWayDesign? design({int? shortContinuity, int? longContinuity}) {
    // Read once into locals so the compiler can see the null checks below: a
    // `!` on each field would say the same thing without proving it.
    final double? s = spanM;
    final double? l = otherSpanM;
    final double? wu = wuKnm2;
    final double? wd = wDeadKnm2;
    final double? wl = wLiveKnm2;
    final double? fc = fcu;
    final double? fySteel = fy;
    final double? c = coverMm;
    final double? bar = barMm;
    if (s == null || l == null || wu == null || wd == null || wl == null) {
      return null;
    }
    if (fc == null || fySteel == null || c == null || bar == null) return null;
    return designTwoWaySolid(
      shortSpan: s,
      longSpan: l,
      wuKnm2: wu,
      wDeadKnm2: wd,
      wLiveKnm2: wl,
      fcu: fc,
      fy: fySteel,
      coverMm: c,
      barMm: bar,
      shortContinuity: shortContinuity ?? this.shortContinuity,
      longContinuity: longContinuity ?? this.longContinuity,
      thicknessOverrideMm: thicknessMm,
    );
  }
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
  );
}
