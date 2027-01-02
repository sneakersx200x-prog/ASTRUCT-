// Pile caps from the model: the pile decision, the count, the cap, the checks.
//
// Until this file, a pile cap existed only as numbers an engineer typed on
// `pile_cap_screen.dart`, and the geotech engine's own `pileGroup` had no
// caller at all. So the app could design a cap it had been handed and could not
// answer the question the sheet S-04 asks: for this building, is this column on
// piles, how many, how far apart, and how big is the cap.
//
// What decides what here, and what does not:
//
//  * The **capacity** is `pileCapacity` of the geotech engine, on the layers of
//    a borehole at the founding level and below it. It is not a table and not a
//    default: ECP 203 has no pile clause (see `kPileBasis`), the capacity is
//    geotechnical, and the geotechnical code is not held.
//  * The **count** is the service load over that capacity, rounded up. The
//    service load is the column's own factored load over the project's own
//    service ratio - the same division the footings engine makes, so the two
//    cannot be two answers to one physical relationship.
//  * The **length** is the shortest the borehole allows that carries the pile's
//    share, from `pileGroup`, and its tip layer is checked there: a tip in fill
//    or under a stronger stratum is refused with the reason.
//  * The **spacing and the edge** are practice, not a clause, and are labelled
//    as such on every row they produce. 3 diameters between centres is what a
//    designer draws and what this engine's own PILE SPACING row compares
//    against; the edge is the pile's own radius plus the cap's cover and one
//    bottom bar, which is geometry - the pile has to be inside the cap.
//  * The **thickness** starts at the code's floor (cl. 6-7-1 item 5, printed
//    p.6-69: 400 mm or the smaller column dimension) and grows in 50 mm steps
//    until the cap's own checks are all within limit. The engine does the
//    checking; nothing here decides a check.
//
// A column the design did not reach, a borehole that is not on the project, a
// grade nobody entered: each is a name, not a zero, and the screen prints it.
// Pure Dart: no Flutter, no file, and no Arabic - the sentences are keys.

import 'dart:math' as math;

import '../../input/project/element_fields.dart';
import '../../input/project/geotech_project.dart';
import '../../input/project/project.dart';
import '../../input/tools/foundation_steel.dart';
import '../../results/service_ratio_read.dart' show serviceRatioReadOf;
import '../column/column_engine.dart';
import '../geotech/geotech_engine.dart';
import '../model/building_model.dart';
import '../model/model_footings.dart' show gridLines;
import 'pile_cap_engine.dart';
import '../../input/project/crack_section.dart';
import '../../input/covers/cover_table.dart'
    show CoverColumn, DesignCover, designCover;
import '../../input/project/project_inputs.dart'
    show ProjectInputs, designFireMm;
import '../../input/tools/crack_width.dart';

/// The spacing between pile centres this engine draws, as a multiple of the
/// diameter. Practice: ECP 203 sets no pile spacing, and the number is printed
/// with the word practice beside it wherever it is used.
const double kPilePracticeSpacingFactor = 3.0;

/// The diameter this engine starts from when the project names none, mm.
///
/// Practice, and the commonest bored pile in Egypt. It is a starting value and
/// nothing else: the report's own diameter replaces it, and the screen prints
/// which of the two decided the cap.
const double kPilePracticeDiameterMm = 600;

/// The bearing layer's undrained strength above which a bulb is worth forming,
/// kPa. Practice, from the under-reamed pile's own use note in the geotech
/// engine; below it the type is the plain bored pile.
const double kStiffClayCuKpa = 50;

/// The allowable capacity below which the geotech engine recommends piles at
/// all. It is that engine's own line, restated here only so this file can say
/// which way the recommendation went without a second copy of the rule.
const double kPilesBelowBearingKpa = 100;

/// What the cap design needs from the project, one field per number.
///
/// Null is not zero: a field the project has not entered stops the design by
/// name. The grades, the cover, the aggregate and the service ratio are the
/// same numbers the footings screen writes, because a cap and a pad under one
/// building are made of one concrete.
class PileDesignConfig {
  const PileDesignConfig({
    required this.soil,
    required this.foundingDepthM,
    this.groundLevelM = 0,
    this.pileType,
    this.diameterMm,
    this.lengthM,
    this.safetyFactor = 2.5,
    // No default: 75 used to stand in for a project that entered no cover, so
    // a cap was detailed to a number written in the code. The reader below
    // always states one - the card's number when the project has it, and the
    // cap refuses by name when the exposure section is absent.
    required this.coverMm,
    this.coverSectionMissing = false,
    this.bottomBarMm = 20,
    this.aggregateMm,
    this.fcu,
    this.fy,
    this.gammaC = 1.5,
    this.gammaS = 1.15,
    this.serviceRatio,
    this.spacingFactor = kPilePracticeSpacingFactor,
    required this.exposureSection,
  });

  /// The boreholes, as the project keeps them.
  final List<Borehole> soil;

  /// The founding level, m below ground.
  final double foundingDepthM;

  /// The ground level the tip's level is printed against, m.
  final double groundLevelM;

  /// The pile the engineer chose, or null to take the decision from the soil.
  final PileType? pileType;

  /// The diameter the engineer chose, or null to take the practice one.
  final double? diameterMm;

  /// The length the engineer chose, or null to take the shortest that carries
  /// the share.
  final double? lengthM;
  final double safetyFactor;

  final double coverMm;

  /// The project states no exposure section, so [coverMm] is the card's number
  /// and not a table cell. Written by [pileDesignConfigOf] from the table's own
  /// null, so the cap's refusal and its cover come from one reader.
  final bool coverSectionMissing;
  final double bottomBarMm;
  final double? aggregateMm;
  final double? fcu;
  final double? fy;
  final double gammaC, gammaS;

  /// The project's factored-over-service ratio. The count divides by it: the
  /// capacity is a service value and the column's load is a factored one.
  final double? serviceRatio;

  final double spacingFactor;

  /// The project's exposure section of table 4-11, which is where a crack
  /// width limit comes from. It was a flat 0.2 mm for every cap, so a project
  /// in section 4 was designed to a limit the code does not give it and one in
  /// section 1 was given steel it did not need.
  final ExposureSection? exposureSection;

  /// What this config is missing, named one at a time.
  List<String> get missing => <String>[
    if (soil.isEmpty) 'the boreholes',
    if (foundingDepthM <= 0) 'the founding level',
    if (fcu == null) 'the concrete grade f_cu',
    if (fy == null) 'the steel grade f_y',
    if (aggregateMm == null) 'the nominal maximum aggregate size',
    if (serviceRatio == null || serviceRatio! <= 0)
      'the dead-to-live split the service load is taken with',
    if (exposureSection == null)
      'the exposure section of table 4-11, which the crack width limit w_max '
          'is read from',
  ];
}

/// The pile the soil and the load give: its type, size, length and capacity.
class PileDecision {
  const PileDecision({
    required this.type,
    required this.diameterMm,
    required this.lengthM,
    required this.capacityKN,
    required this.count,
    required this.serviceKN,
    required this.tipDepthM,
    required this.tipLevelM,
    required this.tipLayer,
    required this.notes,
    required this.typeFromSoil,
    required this.diameterFromSoil,
  });

  final PileType type;
  final double diameterMm, lengthM;

  /// The allowable capacity of one pile at [lengthM], kN. A service value.
  final double capacityKN;

  /// How many piles the column's service load needs at that capacity.
  final int count;
  final double serviceKN;
  final double tipDepthM, tipLevelM;

  /// The layer the tip sits in, or null when the tip lands in no recorded layer.
  final SoilLayer? tipLayer;

  /// Why the type and the diameter are what they are, as keys the screen
  /// translates. The practice lines say practice.
  final List<String> notes;

  /// True when this file chose the type from the soil rather than taking the
  /// engineer's.
  final bool typeFromSoil;

  /// True when this file took the practice diameter rather than the engineer's.
  final bool diameterFromSoil;
}

/// The decision, or the reason there is none.
class PileDecisionResult {
  const PileDecisionResult({
    this.decision,
    this.missing = const <String>[],
    this.refused = const <String>[],
  });

  final PileDecision? decision;

  /// The inputs nobody entered, in the config's own names.
  final List<String> missing;

  /// Why the soil gives no decision, in sentences the screen translates.
  final List<String> refused;
}

/// The pile type the bearing layer points at, and the sentence that says why.
///
/// The types and their use notes are the geotech engine's own; this reads them
/// rather than restating them, so a type added there is a type considered here.
(PileType, String)? _typeForLayer(SoilLayer layer) {
  switch (layer.kind) {
    case SoilKind.clay:
    case SoilKind.siltyClay:
      if (layer.cuKpa >= kStiffClayCuKpa) {
        return (
          PileType.underReamed,
          'stiff clay at the founding level: an under-reamed pile takes its '
              'end bearing on a widened base (practice)',
        );
      }
      return (
        PileType.boredCastInSitu,
        'soft to medium clay at the founding level: a bored cast in situ pile '
            'carries the load on skin friction down to a deeper stratum '
            '(practice)',
      );
    case SoilKind.sand:
    case SoilKind.siltySand:
      if (layer.sptN > 0 && layer.sptN <= 10) {
        return (
          PileType.drivenPrecast,
          'loose sand at the founding level: driving compacts the ground around '
              'the pile and raises its skin friction (practice)',
        );
      }
      return (
        PileType.boredCastInSitu,
        'medium to dense sand at the founding level: a bored cast in situ pile '
            '(practice)',
      );
    case SoilKind.gravel:
      return (
        PileType.boredCastInSitu,
        'gravel at the founding level: a bored cast in situ pile, cased where '
            'the ground needs it (practice)',
      );
    case SoilKind.fill:
      return (
        PileType.boredCastInSitu,
        'fill at the founding level: the pile passes through it and bears below '
            '(practice)',
      );
    case SoilKind.rock:
      // End bearing on rock is the report's number and this engine substitutes
      // none, so a pile socketed in rock has no capacity to count with.
      return null;
  }
}

/// The borehole whose layers cover the founding level, or the first one.
Borehole _governingHole(List<Borehole> soil, double foundingDepthM) {
  for (final b in soil) {
    if (b.layerAt(foundingDepthM) != null) return b;
  }
  return soil.first;
}

/// The pile decision: type from the soil, capacity from the layers, count from
/// the load.
PileDecisionResult decidePile({
  required PileDesignConfig config,
  required double factoredKN,
}) {
  final missing = config.missing;
  if (missing.isNotEmpty) return PileDecisionResult(missing: missing);
  if (soilIsSample(config.soil)) {
    return const PileDecisionResult(
      refused: <String>[
        'the soil on the project is the sample, so there is no capacity and no '
            'count to make from it',
      ],
    );
  }
  final hole = _governingHole(config.soil, config.foundingDepthM);
  final founding = hole.layerAt(config.foundingDepthM);
  if (founding == null) {
    return const PileDecisionResult(
      refused: <String>[
        'no layer is recorded at the founding level, so there is no pile type '
            'to choose and no capacity to compute',
      ],
    );
  }

  final notes = <String>[];
  PileType type;
  var typeFromSoil = false;
  if (config.pileType != null) {
    type = config.pileType!;
  } else {
    final chosen = _typeForLayer(founding);
    if (chosen == null) {
      return const PileDecisionResult(
        refused: <String>[
          'rock at the founding level: the end bearing on rock is the report\'s '
              'own number, and this engine substitutes none, so no pile '
              'capacity is computed here',
        ],
      );
    }
    type = chosen.$1;
    typeFromSoil = true;
    notes.add(chosen.$2);
  }
  final info = pileTypes[type]!;

  var diameterFromSoil = false;
  final double diameter;
  if (config.diameterMm != null) {
    diameter = config.diameterMm!;
  } else {
    diameterFromSoil = true;
    diameter = kPilePracticeDiameterMm.clamp(
      info.shaftMinMm,
      info.shaftMaxMm,
    );
  }
  if (diameterFromSoil) {
    notes.add(
      'the diameter is practice, not a clause: the report\'s own diameter '
          'replaces it',
    );
  }

  final bottomM = hole.bottomM;
  final maxLengthM = math.max(0.0, bottomM - config.foundingDepthM);
  if (maxLengthM <= 0) {
    return const PileDecisionResult(
      refused: <String>[
        'the borehole ends at or above the founding level, so there is no layer '
            'for a pile to stand in',
      ],
    );
  }
  final length = config.lengthM ?? maxLengthM;
  final service = config.serviceRatio! > 0 ? factoredKN / config.serviceRatio! : 0.0;
  if (service <= 0) {
    return const PileDecisionResult(
      refused: <String>[
        'the column carries no load at its base, so there is nothing to put on '
            'a pile',
      ],
    );
  }

  PileInputs inputsAt(double l) => PileInputs(
    type: type,
    diameterMm: diameter.toDouble(),
    lengthM: l,
    layers: hole.layers,
    gwtDepthM: hole.gwtDepthM,
    safetyFactor: config.safetyFactor,
  );

  // The group at the engineer's length gives the count; the shortest length
  // that carries that share is what the tip is set at. Two passes, because a
  // longer pile carries more and can need one fewer - the second pass settles
  // it, and a third cannot move it further on any soil whose capacity rises
  // with length.
  var group = pileGroup(
    totalLoadKN: service,
    base: inputsAt(length),
    foundingDepthM: config.foundingDepthM,
    boreholeBottomM: bottomM,
    groundLevelM: config.groundLevelM,
  );
  if (!group.feasible || group.count < 1) {
    return PileDecisionResult(
      refused: <String>[
        'no pile of ${diameter.toStringAsFixed(0)} mm in this borehole carries '
            '${service.toStringAsFixed(0)} kN: the layers, the diameter or the '
            'length is missing an input',
      ],
    );
  }
  var count = group.count;
  var pileLength = group.requiredLengthM;
  var capacity = pileCapacity(inputsAt(pileLength)).allowableKN;
  final second = capacity <= 0 ? count : (service / capacity).ceil();
  if (second >= 1 && second < count) {
    count = second;
    final again = pileGroup(
      totalLoadKN: service,
      base: inputsAt(pileLength),
      foundingDepthM: config.foundingDepthM,
      boreholeBottomM: bottomM,
      groundLevelM: config.groundLevelM,
    );
    if (again.feasible && again.count >= 1) {
      pileLength = math.min(pileLength, again.requiredLengthM);
    }
    capacity = pileCapacity(inputsAt(pileLength)).allowableKN;
  }
  if (capacity <= 0) {
    return const PileDecisionResult(
      refused: <String>[
        'the pile capacity is zero at this length, so no count is reported',
      ],
    );
  }

  if (group.warning.isNotEmpty) notes.add(group.warning);

  final tipLayer = _layerAtDepth(hole.layers, config.foundingDepthM + pileLength);
  return PileDecisionResult(
    decision: PileDecision(
      type: type,
      diameterMm: diameter.toDouble(),
      lengthM: pileLength,
      capacityKN: capacity,
      count: count,
      serviceKN: service,
      tipDepthM: config.foundingDepthM + pileLength,
      tipLevelM: config.groundLevelM - (config.foundingDepthM + pileLength),
      tipLayer: tipLayer,
      notes: notes,
      typeFromSoil: typeFromSoil,
      diameterFromSoil: diameterFromSoil,
    ),
  );
}

SoilLayer? _layerAtDepth(List<SoilLayer> layers, double depthM) {
  for (final l in layers) {
    if (depthM > l.fromM && depthM <= l.toM) return l;
  }
  return null;
}

/// Where the piles stand under a cap of [count], and how big the cap is.
///
/// Every number here is either geometry (the pile has to fit inside the cap
/// with its cover) or practice (the spacing), and the caller prints which.
class PileCapGeometry {
  const PileCapGeometry({
    required this.count,
    required this.cols,
    required this.rows,
    required this.spacingMm,
    required this.edgeMm,
    required this.lengthMm,
    required this.widthMm,
    required this.fractions,
  });

  final int count, cols, rows;

  /// The least centre-to-centre distance, mm.
  final double spacingMm;

  /// Pile centre to cap face, mm.
  final double edgeMm;
  final double lengthMm, widthMm;

  /// Each pile's position as a fraction of the cap's length and width, in the
  /// order [PileCapInput.pileFractions] reads them.
  final List<(double, double)> fractions;

  /// The least distance between two pile centres, mm: the spacing itself, or
  /// the diagonal when the rows are staggered. One pile has none.
  double? get leastSpacingMm {
    if (count < 2) return null;
    var least = double.infinity;
    for (var a = 0; a < fractions.length; a++) {
      for (var b = a + 1; b < fractions.length; b++) {
        final dx = (fractions[a].$1 - fractions[b].$1) * lengthMm;
        final dy = (fractions[a].$2 - fractions[b].$2) * widthMm;
        final d = math.sqrt(dx * dx + dy * dy);
        if (d < least) least = d;
      }
    }
    return least.isFinite ? least : null;
  }
}

/// The cap a count of piles needs, on the practice spacing.
///
/// The rows are centred on the cap's own centre line, so a count that does not
/// fill its last row - five, seven, ten - is still a group whose centroid is
/// the column's position. An off-centre row would put a moment on the cap that
/// the building does not have.
PileCapGeometry pileCapGeometry({
  required int count,
  required double diameterMm,
  required double coverMm,
  required double bottomBarMm,
  double spacingFactor = kPilePracticeSpacingFactor,
}) {
  if (count < 1) {
    return const PileCapGeometry(
      count: 0,
      cols: 0,
      rows: 0,
      spacingMm: 0,
      edgeMm: 0,
      lengthMm: 0,
      widthMm: 0,
      fractions: <(double, double)>[],
    );
  }
  final cols = math.sqrt(count).ceil();
  final rows = (count / cols).ceil();
  final spacing = spacingFactor * diameterMm;
  // The pile's own radius, then the cap's cover and one bottom bar: the pile
  // face stands a cover inside the cap, which is geometry and not a rule about
  // piles.
  final edge = diameterMm / 2 + coverMm + bottomBarMm;

  // The positions first, in a frame of their own: a row that carries fewer
  // piles than the one above it moves the group's centroid, and the column
  // stands on the centroid - that is the whole point of a pile group. So the
  // positions are laid out, the centroid measured, and everything shifted onto
  // it; the cap is then drawn around the shifted group with the edge distance
  // at every extreme pile.
  final raw = <(double, double)>[];
  for (var r = 0; r < rows; r++) {
    final inRow = math.min(cols, count - r * cols);
    for (var c = 0; c < inRow; c++) {
      raw.add((
        (c - (inRow - 1) / 2) * spacing,
        (r - (rows - 1) / 2) * spacing,
      ));
    }
  }
  final cx = raw.map((p) => p.$1).reduce((a, b) => a + b) / raw.length;
  final cy = raw.map((p) => p.$2).reduce((a, b) => a + b) / raw.length;
  var maxX = 0.0, maxY = 0.0;
  for (final p in raw) {
    maxX = math.max(maxX, (p.$1 - cx).abs());
    maxY = math.max(maxY, (p.$2 - cy).abs());
  }
  final length = 2 * (maxX + edge);
  final width = 2 * (maxY + edge);
  final fractions = <(double, double)>[
    for (final p in raw)
      ((p.$1 - cx + length / 2) / length, (p.$2 - cy + width / 2) / width),
  ];
  return PileCapGeometry(
    count: count,
    cols: cols,
    rows: rows,
    spacingMm: spacing,
    edgeMm: edge,
    lengthMm: length,
    widthMm: width,
    fractions: fractions,
  );
}

/// One cap: the column it stands under, its piles, its size and its design.
class PileCapAtColumn {
  const PileCapAtColumn({
    required this.column,
    required this.geometry,
    required this.input,
    required this.result,
    required this.serviceKN,
    required this.capacityKN,
    required this.pileLengthM,
    required this.notes,
    required this.thicknessSteps,
  });

  /// The column's own code, C1, C2 ..., as the column design names it.
  final String column;
  final PileCapGeometry geometry;

  /// The cap as the pile cap engine takes it.
  final PileCapInput input;

  /// The engine's design, or null when a grade is missing from the input.
  final PileCapResult? result;
  final double serviceKN, capacityKN, pileLengthM;

  /// The sentences this cap owes its reader, as keys: the practice lines, the
  /// soil's own notes, and the tip layer's warning.
  final List<String> notes;

  /// How many 50 mm steps the thickness took to reach a cap that closes.
  final int thicknessSteps;

  int get count => geometry.count;
  double get lengthMm => geometry.lengthMm;
  double get widthMm => geometry.widthMm;
  double get thicknessMm => input.thicknessMm;

  /// True when no row on the cap is over its limit. The cap may still carry a
  /// review row - the anchorage a bent bar answers - and [needsReview] says so.
  bool get closes => result != null && result!.overLimit == 0;

  /// True when the section is sound but the detail owes an answer: the bottom
  /// bar cannot be straight in this cap, and the tail is the detail's to state.
  bool get needsReview => closes && result!.reviewCount > 0;

  /// True when a row is over its limit: the section itself is not enough.
  bool get fails => result != null && result!.overLimit > 0;
}

/// The caps, and the columns that get none.
class PileCapsFromModel {
  const PileCapsFromModel({
    this.caps = const <PileCapAtColumn>[],
    this.refused = const <(String, String)>[],
    this.missing = const <String>[],
    this.refusal,
    this.decision,
  });

  final List<PileCapAtColumn> caps;

  /// The columns with no cap, by code, each with the reason as a key.
  final List<(String, String)> refused;

  /// What the project has not entered, named one at a time.
  final List<String> missing;

  /// Why there are no caps at all, when the reason is the design rather than a
  /// column. Null when the design ran.
  final String? refusal;

  /// The pile the caps were designed on, when one was decided.
  final PileDecision? decision;

  bool get isEmpty => caps.isEmpty;
}

/// One cap per designed column, on the column's own base load.
///
/// [model] is asked for the column's position on the plan, which decides the
/// column's type in cl. 4-2-2-3's alpha: an interior column takes 4, an edge
/// column 3 and a corner column 2. Without the model every column would be
/// given the interior factor, which is twice the punching capacity the clause
/// allows a corner column.
PileCapsFromModel pileCapsFromColumns(
  ColumnsDesign design, {
  required PileDesignConfig config,
  BuildingModel? model,
}) {
  final missing = config.missing;
  if (missing.isNotEmpty) {
    return PileCapsFromModel(missing: missing);
  }
  if (design.groups.isEmpty) {
    return const PileCapsFromModel(
      refusal: 'the column design did not run, so there is no load to put on a '
          'pile',
    );
  }

  final caps = <PileCapAtColumn>[];
  final refused = <(String, String)>[];
  final unanalysed = design.unanalysed.toSet();
  final corner = <String>{};
  final edge = <String>{};
  if (model != null) {
    final xs = gridLines(model.xSpans);
    final ys = gridLines(model.ySpans);
    for (final c in model.columns) {
      final onX = _nearAny(c.xM, xs);
      final onY = _nearAny(c.yM, ys);
      final atCorner =
          (c.xM - xs.first).abs() < 1e-6 || (c.xM - xs.last).abs() < 1e-6;
      final atCornerY =
          (c.yM - ys.first).abs() < 1e-6 || (c.yM - ys.last).abs() < 1e-6;
      if (atCorner && atCornerY) {
        corner.add(c.id);
      } else if (onX || onY) {
        edge.add(c.id);
      }
    }
  }

  for (var k = 0; k < design.byLocation.length; k++) {
    final rows = design.byLocation[k];
    if (rows.isEmpty) continue;
    final base = rows.first;
    final code = base.code.split('-').first;
    if (unanalysed.contains(code)) continue;
    if (base.puKN <= 0) {
      refused.add((code, 'no base load'));
      continue;
    }
    if (!base.settled) {
      refused.add((code, 'the sizing loop did not settle'));
      continue;
    }
    final decided = decidePile(config: config, factoredKN: base.puKN);
    if (decided.decision == null) {
      refused.add((
        code,
        decided.missing.isNotEmpty
            ? decided.missing.first
            : (decided.refused.isNotEmpty
                  ? decided.refused.first
                  : 'no pile decision'),
      ));
      continue;
    }
    final d = decided.decision!;
    final geometry = pileCapGeometry(
      count: d.count,
      diameterMm: d.diameterMm,
      coverMm: config.coverMm,
      bottomBarMm: config.bottomBarMm,
      spacingFactor: config.spacingFactor,
    );
    final columnType = corner.contains(code)
        ? 3
        : (edge.contains(code) ? 2 : 1);
    final mx = base.mxByStoreyKNm.isNotEmpty
        ? base.mxByStoreyKNm.first
        : base.mxKNm;
    final my = base.myByStoreyKNm.isNotEmpty
        ? base.myByStoreyKNm.first
        : base.myKNm;

    final floorThickness = math.max(
      kPileCapMinThicknessMm,
      math.min(base.bMm, base.hMm),
    );
    var thickness = floorThickness;
    var steps = 0;
    PileCapResult? result;
    PileCapInput? input;
    // The thickness grows until the checks a thicker cap can answer are
    // within limit - punching, the two shear planes, the two flexures. A cap
    // that fails the clear spacing or the minimum steel does not fail for want
    // of depth: growing it was the reason every cap ran to 1.45 m and stopped
    // there with the same rows still over.
    for (var step = 0; step <= 20; step++) {
      final i = PileCapInput(
        lengthMm: geometry.lengthMm,
        widthMm: geometry.widthMm,
        thicknessMm: thickness,
        coverMm: config.coverMm,
        coverSectionMissing: config.coverSectionMissing,
        fcu: config.fcu,
        fy: config.fy,
        gammaC: config.gammaC,
        gammaS: config.gammaS,
        columnType: columnType,
        columnXMm: base.bMm,
        columnYMm: base.hMm,
        puKn: base.puKN,
        mxKnm: mx,
        myKnm: my,
        psKn: d.serviceKN,
        // The service moments by the same division the service axial takes:
        // one ratio, used the same way for the load and the moments it came
        // with. Without them the cap's own capacity row compared an ultimate
        // pile load against an allowable and failed a cap that was within it.
        msXKnm: config.serviceRatio != null && config.serviceRatio! > 0
            ? mx / config.serviceRatio!
            : null,
        msYKnm: config.serviceRatio != null && config.serviceRatio! > 0
            ? my / config.serviceRatio!
            : null,
        pileDiameterMm: d.diameterMm,
        pileCapacityKn: d.capacityKN,
        pileCount: d.count,
        pileFractions: geometry.fractions,
        bottomBarMm: config.bottomBarMm,
        maxAggregateMm: config.aggregateMm,
        exposureWmaxMm: config.exposureSection!.wMaxMm,
      );
      final r = designPileCap(i);
      input = i;
      result = r;
      if (r == null || r.overLimitDrivenByThickness == 0) break;
      thickness += 50;
      steps++;
    }
    if (input == null) continue;

    final List<String> notes = <String>[
      ...d.notes,
      '${geometry.count} pile(s) at ${geometry.spacingMm.toStringAsFixed(0)} '
          'mm centres: practice, not a clause',
      'the cap is ${(geometry.lengthMm / 1000).toStringAsFixed(2)} x '
          '${(geometry.widthMm / 1000).toStringAsFixed(2)} m on a '
          '${thickness.toStringAsFixed(0)} mm thickness, grown from the '
          'cl. 6-7-1 item 5 floor until punching, the two shear planes and '
          'the two flexures closed',
    ];
    // The rows a thicker cap cannot answer are named on the cap itself: a
    // design that fails on its bar spacing or its minimum steel says so, and
    // the reader is not left to wonder why the section stopped growing.
    final List<String> stillOver = <String>[
      for (final CapCheck k in result?.checks ?? const <CapCheck>[])
        if (k.verdict == CapVerdict.overLimit) k.name,
    ];
    if (stillOver.isNotEmpty) {
      notes.add('still over its limit: ${stillOver.join(', ')}');
    }
    final PileCapResult? closed = result;
    if (closed != null &&
        (closed.momentNotDistributedX || closed.momentNotDistributedY)) {
      notes.add(
        'the piles stand on one line on one axis, so the moment there is '
        'carried by the cap itself and not distributed to them',
      );
    }
    caps.add(
      PileCapAtColumn(
        column: code,
        geometry: geometry,
        input: input,
        result: result,
        serviceKN: d.serviceKN,
        capacityKN: d.capacityKN,
        pileLengthM: d.lengthM,
        notes: notes,
        thicknessSteps: steps,
      ),
    );
  }

  for (final code in design.unanalysed) {
    refused.add((code, 'no frame analysis'));
  }

  return PileCapsFromModel(
    caps: caps,
    refused: refused,
    decision: caps.isEmpty ? null : _firstDecision(config, design),
  );
}

PileDecision? _firstDecision(PileDesignConfig config, ColumnsDesign design) {
  for (final rows in design.byLocation) {
    if (rows.isEmpty) continue;
    final base = rows.first;
    if (base.puKN <= 0 || !base.settled) continue;
    final r = decidePile(config: config, factoredKN: base.puKN);
    if (r.decision != null) return r.decision;
  }
  return null;
}

bool _nearAny(double v, List<double> lines) {
  for (final l in lines) {
    if ((v - l).abs() < 1e-6) return true;
  }
  return false;
}

/// The cap design's numbers as the project holds them.
///
/// One reader, so the screen, the plate and the test all design on one set: the
/// ground comes from the `geotech` block, the grades from the project's own,
/// and the service ratio from the loads the footings already size on. A number
/// the project has not entered is null, and the design refuses by name.
PileDesignConfig pileDesignConfigOf(Project? p) {
  final g = geotechOf(p);
  final double? fcu =
      p?.maybeNumber('slab', 'fcu') ?? p?.maybeNumber('footings', 'fcu');
  final ProjectInputs inputs = ProjectInputs(project: p);
  // The cap's card writes `pileCap/cover`; the design read `footings/cover`
  // only, so a cover typed on the cap page never reached the cap it was typed
  // for. The cap's own key comes first, the footing's is the fallback it was.
  final double? typedCover = p?.maybeNumber(kPileCapModule, 'cover') ??
      p?.maybeNumber('footings', 'cover');
  // The cap's cover: the number the project typed, raised to جدول (٤-١٣) for
  // the project's section and to the fire table - and the table's own cell when
  // the project typed none. 75 used to be the whole answer, a number written in
  // the code that became the cap's cover whatever the section said, so a
  // section-3 building was detailed with the cover of a mild environment.
  final DesignCover? capCover = designCover(
    // No 75 in the code: a project that typed no cover gets the table's own
    // number, which is a cell somebody can point at, and 0 as the typed value
    // is the honest statement that he typed none - `designCoverOrNull` takes
    // the largest of typed, table, fire and durability.
    typedMm: typedCover ?? 0,
    section: projectExposureSection(p),
    column: CoverColumn.general,
    fcu: fcu ?? 0,
    largestBarMm: 20,
    fireMm: designFireMm(inputs, 'footings'),
  );
  // A project with no exposure section: the cap still has to be drawn, so the
  // card's number stands and the fallback is written here, at the one caller,
  // instead of inside the table function where it was invisible. Moving this to
  // a named refusal is the next step of this branch - the cap's row names the
  // section, it does not read a table cell nobody looked up.
  // 0 only in the refused case, where `coverSectionMissing` stops the design
  // before the number is used.
  final double capCoverMm = capCover?.mm ?? 0;
  // The refusal, written where the cover is computed: `designCover` answered
  // null, which is the one fact the cap's gap list needs.
  final bool coverSectionMissing = capCover == null;
  return PileDesignConfig(
    soil: g.boreholes,
    foundingDepthM: g.foundingDepthM,
    groundLevelM: g.groundLevelM,
    coverMm: capCoverMm,
    coverSectionMissing: coverSectionMissing,
    bottomBarMm: 20,
    aggregateMm:
        p?.maybeNumber(kPileCapModule, 'aggregate') ??
        p?.maybeNumber('footings', 'aggregate'),
    fcu: fcu,
    fy: p?.maybeNumber('slab', 'fy') ?? p?.maybeNumber('footings', 'fy'),
    serviceRatio: serviceRatioReadOf(p).ratio,
    exposureSection: projectExposureSection(p),
  );
}
