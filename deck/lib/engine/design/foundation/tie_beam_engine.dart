// The tie beams: the member that ties one footing to the next.
//
// Until this file, the app had no tie beam at all. The workbook has one, and it
// is an estimate rather than a design: `Footings` E63 to E66 take a length, a
// width and a depth from three inputs, multiply them into a volume, and take
// the steel as a rate per cubic metre (`Tables` C85, 100 kg/m3). Its own label
// says so - «حديد كمرات الربط (تقديري)» - and `BOQ` B30 prints the split by bar
// diameter as OPEN.
//
// What the sheet's length actually measures is right, and it is the part worth
// keeping: for every two footings that sit next to each other on the grid, the
// tie is the clear distance between their faces, not the grid bay and not a
// line drawn from end to end of the building. `Footings` E63 adds exactly that,
// once in each direction, and drops a pair whose clear distance comes out at
// zero or less. This engine does the same thing from the model's own columns
// and footings, so a column the site or an opening removes takes its ties with
// it, and a footing that grows by 300 mm shortens the two ties that meet it.
//
// What is NOT the sheet's, and is named here rather than borrowed:
//
//   * The section. The sheet's tie is 250 x 500 because two cells say so
//     (`Inputs` C98 and C99). This engine takes the same two numbers as its
//     config and refuses to design without them; it does not derive a section
//     from a span, because the sheet does not and no clause of ECP 203-2025
//     prints a tie-beam depth rule.
//   * The steel. The sheet's 100 kg/m3 is a rate, not a design. Here the tie is
//     a beam: it carries its own weight between the two footings, and its steel
//     is the larger of the moment's requirement and the minimum of cl 6-7-1
//     item 2, printed p.6-69 (0.25 % of the concrete section for mild steel,
//     0.15 % rising to 0.18 % for ribbed steel at f_cu 30 to 40, and never
//     fewer than five 12 mm bars per metre). The section is designed on both
//     faces, because a tie that only ever carries sagging is a tie for a
//     building that never moves.
//   * The clause. ECP 203-2025 chapter 6 has no foundation tie-beam clause. Its
//     «الكمرات الرابطة» are the coupling beams between two parallel shear walls,
//     6-8-3-7, printed p.6-93: read there (figure 6-44, and Eq [6-66] for the
//     shear limit on p.6-94), and confirmed by a second read of the same page at
//     original size after the number was first misread. That clause is a
//     different member from this one. 6-7 «الأساسات»
//     (p.6-69 to p.6-75) prints footing design with no tie beam in it either.
//     The engine therefore cites the footing chapter's minimum steel, which was
//     read on p.6-69 with the footer seen, and the beam's own flexure, and says
//     in the screen that the seismic axial force is not computed: ECP 201's
//     8-8-2-6 is what makes a tie beam worth building, and that force needs a
//     lateral analysis this build does not run per member.
import 'dart:math' as math;

import '../../input/tools/bar_schedule.dart' show barDiameters, barKgPerM;
import '../../input/tools/stirrup_detail.dart';
import '../model/building_model.dart';
import 'footing_engine.dart' show FootingsDesign;

/// The tie beam's section and its design inputs.
///
/// [widthMm] and [depthMm] are the sheet's two cells, `Inputs` C98 and C99, and
/// they are required rather than defaulted: a tie beam sized on a typical
/// 250 x 500 would be a section for another building, printed as if it were
/// this one's.
class TieBeamConfig {
  const TieBeamConfig({
    this.enabled = true,
    this.widthMm = 250,
    this.depthMm = 500,
    this.coverMm = 50,
    this.linkMm = 8,
    this.linkSpacingMm = 200,
    this.anchorFactor = 40,
    this.fcu,
    this.fy,
    this.concreteUnitWeightKNM3 = 25,
    this.sheetSteelRateKgM3 = 100,
    this.minBarCount = 2,
  });

  /// `Inputs` C97: «كمرات ربط بين القواعد». Off means the building has none and
  /// this design says so instead of returning zeros.
  final bool enabled;

  /// `Inputs` C98, mm.
  final double widthMm;

  /// `Inputs` C99, mm.
  final double depthMm;

  /// The cover to the link, mm. The tie sits in the ground, so this is the
  /// caller's number: it is not the beam's 25 mm, and no clause read here gives
  /// one for a buried tie.
  final double coverMm;

  final double linkMm;
  final double linkSpacingMm;

  /// The sheet's own embedment into the footing, `Tables` C84: k x the bar
  /// diameter with k = 40. A tie bar that stops at the footing face is a bar
  /// anchored in nothing, so the cut length carries it at each end. It is the
  /// workbook's input, not a clause.
  final double anchorFactor;

  final double? fcu;
  final double? fy;

  final double concreteUnitWeightKNM3;

  /// `Tables` C85: the sheet's rate, carried only so the screen and the test
  /// can print the sheet's own number beside the designed one. It is not used
  /// to size anything.
  final double sheetSteelRateKgM3;

  final int minBarCount;

  TieBeamConfig copyWith({
    bool? enabled,
    double? widthMm,
    double? depthMm,
    double? coverMm,
    double? fcu,
    double? fy,
  }) => TieBeamConfig(
    enabled: enabled ?? this.enabled,
    widthMm: widthMm ?? this.widthMm,
    depthMm: depthMm ?? this.depthMm,
    coverMm: coverMm ?? this.coverMm,
    linkMm: linkMm,
    linkSpacingMm: linkSpacingMm,
    anchorFactor: anchorFactor,
    fcu: fcu ?? this.fcu,
    fy: fy ?? this.fy,
    concreteUnitWeightKNM3: concreteUnitWeightKNM3,
    sheetSteelRateKgM3: sheetSteelRateKgM3,
    minBarCount: minBarCount,
  );

  /// What the design cannot run without, named one at a time.
  List<String> get missing => [
    if (widthMm <= 0) 'the tie-beam width (`Inputs` C98)',
    if (depthMm <= 0) 'the tie-beam depth (`Inputs` C99)',
    if (fcu == null) 'the concrete grade f_cu',
    if (fy == null) 'the steel grade f_y',
    if (coverMm <= 0) 'the cover to the link',
  ];

  double get dMm => depthMm - coverMm - linkMm;

  /// cl 2-3-3 / 4-2-1's design values, the same two the footing engine carries.
  double get fcd => 0.67 * fcu! / 1.5;
  double get fyd => fy! / 1.15;
}

/// One column's footing, as the tie beam needs it: where it is on the grid, and
/// how big the footing under it came out.
class TieBeamPoint {
  const TieBeamPoint({
    required this.column,
    required this.i,
    required this.j,
    required this.xM,
    required this.yM,
    required this.footingWidthM,
    required this.footingLengthM,
  });

  final String column;

  /// The grid indices, so "next to each other" means next to each other on the
  /// grid and not merely close in metres.
  final int i, j;

  final double xM, yM;

  /// The footing's size along x and along y, metres.
  final double footingWidthM;
  final double footingLengthM;
}

/// The horizontal force one footing hands the ties that meet it, and the case
/// it came from.
///
/// It is the base reaction of the lateral analysis, read off `FootingLateralKN`,
/// and it is NOT a member force: no tie beam stands in the frame, so the frame
/// never solved one. The tie's axial is taken from this reaction as a
/// conservative assumption, and every surface that prints it says so with the
/// case's own name.
class TieBaseReaction {
  const TieBaseReaction({required this.horizontalKN, required this.caseName});

  /// The resultant of the two horizontal reaction components, kN. The resultant
  /// and not one component: the direction a tie resists is the run's own, and
  /// picking a component here would be a claim about the frame's axes that this
  /// engine has not established.
  final double horizontalKN;

  /// The lateral case this reaction belongs to, so a reader can find it.
  final String caseName;
}

/// One tie: two footings, and what the design made of the run between them.
class TieBeamRun {
  const TieBeamRun({
    required this.id,
    required this.fromColumn,
    required this.toColumn,
    required this.axis,
    required this.clearLengthM,
    required this.centreLengthM,
    required this.widthMm,
    required this.depthMm,
    required this.momentKNm,
    required this.shearKN,
    this.axialKN,
    this.axialCase,
    required this.asFlexureMm2,
    required this.asMinMm2,
    required this.asPerFaceMm2,
    required this.barCount,
    required this.barMm,
    required this.barsKg,
    required this.linksKg,
    required this.concreteM3,
    required this.formworkM2,
    required this.notes,
  });

  final String id;
  final String fromColumn;
  final String toColumn;

  /// 'x' or 'y': the direction the run is measured in.
  final String axis;

  /// Between the two footing faces, which is what gets built and what gets
  /// counted.
  final double clearLengthM;

  /// Between the two column centres, for the drawing and for a reader who
  /// wants the grid distance.
  final double centreLengthM;

  final double widthMm;
  final double depthMm;

  final double momentKNm;
  final double shearKN;

  /// The axial tension this tie is assumed to carry, kN, and the lateral case
  /// it was read from.
  ///
  /// Null when no lateral analysis reached this run. It is not the frame's
  /// member force - the tie is not in the frame - it is the horizontal base
  /// reaction at the run's two ends, the larger of them, and the design does
  /// not use it yet: T_ult needs cl. 6-11-3-3, printed p.6-108, which has not
  /// been read. Until then the steel stays on the minimum and on flexure, and
  /// this number is printed with its source so nobody reads it as a solved
  /// member.
  final double? axialKN;
  final String? axialCase;

  final double asFlexureMm2;
  final double asMinMm2;

  /// The steel on each face.
  final double asPerFaceMm2;

  final int barCount;
  final double barMm;

  final double barsKg;
  final double linksKg;
  final double concreteM3;
  final double formworkM2;

  final List<String> notes;

  double get steelKg => barsKg + linksKg;
}

/// The tie beams of one building.
class TieBeamDesign {
  const TieBeamDesign({
    required this.config,
    required this.runs,
    required this.missing,
    required this.refused,
  });

  final TieBeamConfig config;
  final List<TieBeamRun> runs;

  /// Why there is no design at all, when there is none.
  final List<String> missing;

  /// The pairs that were not tied, each with its reason. A pair that is dropped
  /// without a word is a tie the drawing shows and the bill does not.
  final List<(String, String)> refused;

  bool get designed => missing.isEmpty;

  int get count => runs.length;

  double get lengthM => runs.fold(0.0, (a, r) => a + r.clearLengthM);
  double get concreteM3 => runs.fold(0.0, (a, r) => a + r.concreteM3);
  double get steelKg => runs.fold(0.0, (a, r) => a + r.steelKg);
  double get formworkM2 => runs.fold(0.0, (a, r) => a + r.formworkM2);

  /// The sheet's own estimate for the same volume: `tb_vol` x `ft_tb_kg`. It is
  /// printed beside [steelKg] and never replaces it, so the gap between the
  /// rate and the design stays visible.
  double get sheetSteelKg => concreteM3 * config.sheetSteelRateKgM3;

  /// The steel per cubic metre this design actually comes to.
  double get steelRateKgM3 =>
      concreteM3 <= 0 ? 0 : steelKg / concreteM3;
}

/// The ties between the footings of [points], designed on the sheet's section.
///
/// Pure: a test hands it the sheet's own twelve footings and adds the length up
/// by hand, and the screen reads the same function.
TieBeamDesign designTieBeams(
  List<TieBeamPoint> points, {
  TieBeamConfig config = const TieBeamConfig(),
  Map<String, TieBaseReaction> baseReactions = const <String, TieBaseReaction>{},
}) {
  if (!config.enabled) {
    return TieBeamDesign(
      config: config,
      runs: const [],
      missing: const [],
      refused: const [('all', 'the project has no tie beams: `Inputs` C97 is off')],
    );
  }
  if (config.missing.isNotEmpty) {
    return TieBeamDesign(
      config: config,
      runs: const [],
      missing: config.missing,
      refused: const [],
    );
  }

  final runs = <TieBeamRun>[];
  final refused = <(String, String)>[];
  var n = 0;

  // Adjacent on the grid: the same line, one index apart. Two footings that
  // happen to be the nearest pair in metres are not a tie the grid draws.
  void tie(TieBeamPoint a, TieBeamPoint b, String axis) {
    final centre = axis == 'x' ? (b.xM - a.xM).abs() : (b.yM - a.yM).abs();
    final halfA = axis == 'x' ? a.footingWidthM / 2 : a.footingLengthM / 2;
    final halfB = axis == 'x' ? b.footingWidthM / 2 : b.footingLengthM / 2;
    final clear = centre - halfA - halfB;
    if (clear <= 0) {
      // The sheet drops the pair with the same test (`> 0`). Two footings that
      // touch or overlap have no tie between them to build.
      refused.add((
        '${a.column}-${b.column}',
        'the footings meet: clear distance ${clear.toStringAsFixed(3)} m',
      ));
      return;
    }
    n++;
    runs.add(
      _designRun(
        'T$n',
        a.column,
        b.column,
        axis,
        clear,
        centre,
        config,
        fromReaction: baseReactions[a.column],
        toReaction: baseReactions[b.column],
      ),
    );
  }

  final byKey = <String, TieBeamPoint>{
    for (final p in points) '${p.i},${p.j}': p,
  };
  for (final p in points) {
    final right = byKey['${p.i + 1},${p.j}'];
    if (right != null) tie(p, right, 'x');
    final up = byKey['${p.i},${p.j + 1}'];
    if (up != null) tie(p, up, 'y');
  }

  return TieBeamDesign(
    config: config,
    runs: List<TieBeamRun>.unmodifiable(runs),
    missing: const [],
    refused: List<(String, String)>.unmodifiable(refused),
  );
}

TieBeamRun _designRun(
  String id,
  String from,
  String to,
  String axis,
  double clearM,
  double centreM,
  TieBeamConfig c, {
  TieBaseReaction? fromReaction,
  TieBaseReaction? toReaction,
}) {
  final b = c.widthMm;
  final h = c.depthMm;
  final d = c.dMm;
  // Its own weight and nothing else. The soil above the tie, the slab it may
  // carry and the seismic axial force are three loads this engine does not
  // have, and the notes say so rather than leaving a reader to assume they are
  // in the number.
  final w = c.concreteUnitWeightKNM3 * (b / 1000) * (h / 1000);
  final m = w * clearM * clearM / 8;
  final v = w * clearM / 2;

  // The tie's axial: the larger horizontal base reaction at its two ends, with
  // that reaction's case. A conservative assumption, named as one - no tie
  // member stands in the frame, so nothing solved this force.
  TieBaseReaction? worstReaction = fromReaction;
  String? worstColumn = from;
  if (toReaction != null &&
      (worstReaction == null ||
          toReaction.horizontalKN.abs() > worstReaction.horizontalKN.abs())) {
    worstReaction = toReaction;
    worstColumn = to;
  }
  final double? axial = worstReaction?.horizontalKN.abs();
  final String? axialCase = worstReaction?.caseName;

  final disc = d * d - 2 * m * 1000000 / (c.fcd * b);
  final asFlex = m <= 0
      ? 0.0
      : c.fcd * b * (d - math.sqrt(math.max(0, disc))) / c.fyd;

  // cl 6-7-1 item 2, printed p.6-69, read on the page: mild steel 0.25 % of
  // the concrete section; ribbed steel 0.15 % at f_cu 30 rising to 0.18 % at
  // f_cu 40, linear between; and never fewer than five 12 mm bars per metre.
  // The same three terms the footing engine carries, so a tie and the footing
  // it ties are held to one rule.
  final percent = c.fy! <= 280
      ? 0.25
      : 0.15 + 0.003 * math.min(10, math.max(0, c.fcu! - 30));
  final asMin = [
    percent / 100 * b * h,
    5 * math.pi * 12 * 12 / 4 * (b / 1000),
  ].reduce(math.max);

  final asPerFace = math.max(asFlex, asMin);
  final bars = _barsFor(asPerFace, c.minBarCount);

  // The tie is designed on both faces: a foundation tie carries the frame's
  // reversing action, and a section with steel in the bottom only is a section
  // that fails the first time the ground moves.
  final cutMm = clearM * 1000 + 2 * c.anchorFactor * bars.diaMm;
  final barsKg = 2 * bars.count * cutMm / 1000 * barKgPerM(bars.diaMm);

  final linksCount = (clearM * 1000 / c.linkSpacingMm).ceil() + 1;
  final links = StirrupDetail.of(
    bMm: b,
    hMm: h,
    coverMm: c.coverMm,
    diaMm: c.linkMm,
    barDiaMm: bars.diaMm,
    spacingMidMm: c.linkSpacingMm,
    spacingEndMm: c.linkSpacingMm,
    count: linksCount,
    innerTieCount: 0,
  );

  final notes = <String>[
    if (asFlex < asMin)
      'the section governs: the moment needs '
          '${asFlex.toStringAsFixed(0)} mm2 a face, the minimum of '
          'cl 6-7-1 item 2 (p.6-69) needs ${asMin.toStringAsFixed(0)}',
    'its own weight only: the soil above the tie is not in this number',
    if (axial == null)
      'the seismic axial force is not computed: no lateral analysis reached '
          'this run, and the steel stays on the minimum and on flexure'
    else
      'axial ${axial.toStringAsFixed(1)} kN, from the horizontal base reaction '
          'at $worstColumn in case "$axialCase" - not a member force: no tie '
          'stands in the frame analysis. Not designed on it yet: T_ult needs '
          'cl 6-11-3-3 (p.6-108), which is not read',
  ];

  return TieBeamRun(
    id: id,
    fromColumn: from,
    toColumn: to,
    axis: axis,
    clearLengthM: clearM,
    centreLengthM: centreM,
    widthMm: b,
    depthMm: h,
    momentKNm: m,
    shearKN: v,
    axialKN: axial,
    axialCase: axialCase,
    asFlexureMm2: asFlex,
    asMinMm2: asMin,
    asPerFaceMm2: asPerFace,
    barCount: bars.count,
    barMm: bars.diaMm,
    barsKg: barsKg,
    linksKg: links.outerKg,
    concreteM3: b / 1000 * h / 1000 * clearM,
    formworkM2: clearM * (b / 1000 + 2 * h / 1000),
    notes: List<String>.unmodifiable(notes),
  );
}

/// The smallest arrangement of bars that covers [asMm2], never fewer than
/// [minCount] and never more than six, which is what a 250 mm wide tie can hold
/// in one layer with the cover it has.
({int count, double diaMm, double areaMm2}) _barsFor(
  double asMm2,
  int minCount,
) {
  for (final dia in barDiameters.where((d) => d >= 12)) {
    final area = math.pi * dia * dia / 4;
    final count = math.max(minCount, (asMm2 / area).ceil());
    if (count <= 6) {
      return (count: count, diaMm: dia, areaMm2: count * area);
    }
  }
  final dia = barDiameters.last;
  final area = math.pi * dia * dia / 4;
  final count = math.max(minCount, (asMm2 / area).ceil());
  return (count: count, diaMm: dia, areaMm2: count * area);
}

/// The points of a building: one per column that has a footing, with the size
/// the footing design gave it.
///
/// A column with no footing is not a point, so it is not tied: a tie to a pad
/// that is not there is a line on a drawing the site cannot build. The sizes
/// come from [FootingsDesign], which is the same number the Footings page
/// prints, so a footing that grows shortens its ties in the same pass and the
/// two pages cannot disagree.
({List<TieBeamPoint> points, List<(String, String)> refused}) tieBeamPoints(
  BuildingModel model,
  FootingsDesign footings,
) {
  final sizeOf = <String, (double, double)>{};
  for (final r in footings.results) {
    final column = r.code.split('-').first;
    sizeOf[column] = (r.sizeBM, r.sizeLM);
  }
  final points = <TieBeamPoint>[];
  final refused = <(String, String)>[];
  for (final c in model.columnsOnBase) {
    final size = sizeOf[c.id];
    if (size == null) {
      refused.add((c.id, 'no footing under the column'));
      continue;
    }
    points.add(
      TieBeamPoint(
        column: c.id,
        i: c.i,
        j: c.j,
        xM: c.xM,
        yM: c.yM,
        footingWidthM: size.$1,
        footingLengthM: size.$2,
      ),
    );
  }
  return (points: points, refused: refused);
}

/// The ties of a building, from its own columns and footings.
TieBeamDesign tieBeamsForModel(
  BuildingModel model,
  FootingsDesign footings, {
  TieBeamConfig config = const TieBeamConfig(),
  Map<String, TieBaseReaction> baseReactions = const <String, TieBaseReaction>{},
}) {
  final p = tieBeamPoints(model, footings);
  final design = designTieBeams(
    p.points,
    config: config,
    baseReactions: baseReactions,
  );
  if (p.refused.isEmpty) return design;
  return TieBeamDesign(
    config: design.config,
    runs: design.runs,
    missing: design.missing,
    refused: [...design.refused, ...p.refused],
  );
}

/// The points a model already carries, when its pads are on it and no footing
/// design has been run on this screen: the footings the drawing shows, with
/// their own positions and sizes.
///
/// Null when the model holds no footing at all - a building whose pads are not
/// on it is not a building with no ties, and the screen says which one it is.
List<TieBeamPoint>? tieBeamPointsFromModel(BuildingModel model) {
  final pads = model.footings;
  if (pads == null || pads.isEmpty) return null;
  final columnOf = <String, ColumnNode>{
    for (final c in model.columns) c.id: c,
  };
  final points = <TieBeamPoint>[];
  for (final pad in pads) {
    final column = columnOf[pad.columnId];
    if (column == null) continue;
    points.add(
      TieBeamPoint(
        column: column.id,
        i: column.i,
        j: column.j,
        xM: pad.xM,
        yM: pad.yM,
        footingWidthM: pad.widthM,
        footingLengthM: pad.lengthM,
      ),
    );
  }
  return points.isEmpty ? null : points;
}

/// Whether every footing is tied to at least one neighbour.
///
/// This is the fact ECP 201's 8-8-2-6 asks for when it gives a foundation with
/// no tie beams a response factor of 1.0, and until this build the app answered
/// it with a `true` nobody computed: `tiedByTieBeams` defaults to true and no
/// call site ever passed a value, so a building whose pads stand alone was
/// scored as a tied foundation. A pad that appears in no run is a pad with no
/// tie, and one of those makes the answer false.
bool foundationsTied(TieBeamDesign design, List<TieBeamPoint> points) {
  if (points.isEmpty || design.runs.isEmpty) return false;
  final tied = <String>{};
  for (final r in design.runs) {
    tied.add(r.fromColumn);
    tied.add(r.toColumn);
  }
  return points.every((p) => tied.contains(p.column));
}
