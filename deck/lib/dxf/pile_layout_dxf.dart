// S-04, the pile layout: where every pile under every cap stands.
//
// The plate the set was missing. A pile cap detail (S-03B) gives the cap's
// thickness, its steel and its cover; it does not say how many piles stand
// under which column or where their centres are, and a piling rig reads the
// centres. So this plate is the one the site sets out from, and the tag on each
// cap is the binding to the schedule the way a pad's tag is on the foundation
// plan.
//
// What it draws, and what it refuses to draw:
//
//  * the grid, from the model's own spans, with its dimensions;
//  * each cap as its rectangle on its column, with a pile circle at every
//    centre the design computed - the same fractions the cap was designed on,
//    not a second arrangement drawn to look like it;
//  * the pile diameter and the count on the cap, because those are what the rig
//    orders;
//  * and the sentence the sheet owes: ECP 203 has no pile clause, so the
//    capacity and the spacing are practice, and the plate says so where a man
//    reads the spacing.
//
// A cap with no column in the model is not drawn at the origin. It is named, in
// words, with the reason - the same rule the foundation plan keeps.
import 'dart:math' as math;

import '../engine/design/foundation/pile_cap_from_model.dart';
import '../engine/design/model/building_model.dart';
import '../engine/design/model/model_footings.dart' show columnNumberIn, gridLines;
import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetLanguage;
import 'sheet_grid.dart';

/// One cap as the plate draws it: where it stands and what it holds.
class PileCapOnPlan {
  const PileCapOnPlan({
    required this.code,
    required this.xM,
    required this.yM,
    required this.lengthMm,
    required this.widthMm,
    required this.pileDiameterMm,
    required this.pileFractions,
    required this.leastSpacingMm,
    required this.pileLengthM,
    this.columnCode = '',
  });

  final String code;
  final double xM, yM;
  final double lengthMm, widthMm, pileDiameterMm;

  /// Each pile's centre as a fraction of the cap's length and width, the same
  /// pair the cap was designed on.
  final List<(double, double)> pileFractions;
  final double? leastSpacingMm;

  /// The pile's length below the founding level, m.
  final double pileLengthM;
  final String columnCode;

  int get count => pileFractions.length;
}

/// A cap the plate could not place: designed, and with no column where its code
/// says it stands.
class PileCapUnplaced {
  const PileCapUnplaced({required this.code, required this.reason});

  final String code;
  final String reason;
}

/// What the plate found: the caps it can draw, and the ones it cannot.
class PileCapsOnPlan {
  const PileCapsOnPlan({required this.caps, required this.unplaced});

  final List<PileCapOnPlan> caps;
  final List<PileCapUnplaced> unplaced;
}

/// The caps on the model's own grid, one per column its code names.
PileCapsOnPlan pileCapsOnModel(
  BuildingModel model,
  List<PileCapAtColumn> designed,
) {
  final byId = <String, ColumnNode>{
    for (final ColumnNode c in model.columns) c.id: c,
  };
  final caps = <PileCapOnPlan>[];
  final unplaced = <PileCapUnplaced>[];
  for (final PileCapAtColumn c in designed) {
    final int? n = columnNumberIn(c.column);
    final ColumnNode? column = n == null ? null : byId['C$n'];
    if (column == null) {
      unplaced.add(
        // One key, and the plate prints its own sentence for the count: a cap
        // whose code names no column in the model is not drawn at the origin.
        PileCapUnplaced(
          code: c.column,
          // sheet: deliberately English - a reason a screen translates
          reason: 'its code names no column in the model',
        ),
      );
      continue;
    }
    caps.add(
      PileCapOnPlan(
        code: c.column,
        xM: column.xM,
        yM: column.yM,
        lengthMm: c.lengthMm,
        widthMm: c.widthMm,
        pileDiameterMm: c.input.pileDiameterMm,
        pileFractions: c.geometry.fractions,
        leastSpacingMm: c.geometry.leastSpacingMm,
        pileLengthM: c.pileLengthM,
        columnCode: column.id,
      ),
    );
  }
  return PileCapsOnPlan(caps: caps, unplaced: unplaced);
}

class PileLayoutDxf {
  /// The number this drawing is the sheet of. A plate the register calls built
  /// has to be named by the code that draws it, and this is that name.
  static const String plateNumber = 'S-04';

  const PileLayoutDxf({
    required this.model,
    required this.caps,
    this.unplaced = const <PileCapUnplaced>[],
    this.projectName = '',
    this.date,
    this.language = SheetLanguage.english,
    this.foundingLevelMm,
    this.pileCapacityKn,
  });

  final BuildingModel model;
  final List<PileCapOnPlan> caps;
  final List<PileCapUnplaced> unplaced;
  final String projectName;
  final DateTime? date;
  final SheetLanguage language;

  /// The founding level the caps stand at, mm, when the design states one.
  final double? foundingLevelMm;

  /// The allowable capacity of one pile, kN, when the design states one. It is
  /// printed because a rig and a checker both ask for it, and it is the number
  /// the count was made from.
  final double? pileCapacityKn;

  static const String _layerDims = 'dims';
  static const String _layerText = 'text';

  /// The cap's own outline, and the pile circles inside it. Public because two
  /// shapes share a centre and a reader counting shapes at a centre has to say
  /// which one it counts.
  static const String capLayer = 'pilecaps';
  static const String pileLayer = 'piles';

  List<double> get axisXmm =>
      gridLines(model.xSpans).map((double m) => m * 1000).toList();
  List<double> get axisYmm =>
      gridLines(model.ySpans).map((double m) => m * 1000).toList();

  DxfDocument build({bool sheet = false}) {
    final DxfDocument doc = DxfDocument(
      // sheet: deliberately English - the DXF title field, not a printed label
      title: 'PILE LAYOUT',
      paperWidthMm: 841,
      paperHeightMm: 594,
    );
    final List<double> xs = axisXmm;
    final List<double> ys = axisYmm;
    final double span = math.max(xs.last - xs.first, ys.last - ys.first);
    final SheetGrid grid = SheetGrid(
      xs: xs,
      ys: ys,
      textHeightMm: math.max(180, span / 60),
      bubbleMm: math.max(300, span / 45),
    );
    var minX = xs.first, maxX = xs.last, minY = ys.first, maxY = ys.last;
    for (final PileCapOnPlan c in caps) {
      minX = math.min(minX, c.xM * 1000 - c.lengthMm / 2);
      maxX = math.max(maxX, c.xM * 1000 + c.lengthMm / 2);
      minY = math.min(minY, c.yM * 1000 - c.widthMm / 2);
      maxY = math.max(maxY, c.yM * 1000 + c.widthMm / 2);
    }
    // The bubbles stand at the end of each axis, a fixed room past the plan -
    // and a cap on the last axis reaches that same edge, so the bubble landed
    // inside it. The plan is padded by whatever the bubble needs to clear the
    // concrete: its own radius plus 200 mm, less the room the axis already has.
    final double pad = math.max(0, grid.bubbleMm + 200 - grid.axisRoomMm);
    minX -= pad;
    maxX += pad;
    minY -= pad;
    maxY += pad;
    grid.draw(
      doc,
      around: (minX: minX, maxX: maxX, minY: minY, maxY: maxY),
      layer: _layerDims,
      textLayer: _layerText,
    );

    // The caps and their piles. The pile's centre is the design's own fraction
    // of the cap, so a pile drawn here is a pile the cap was checked on.
    for (final PileCapOnPlan c in caps) {
      final double cx = c.xM * 1000;
      final double cy = c.yM * 1000;
      final double l = c.lengthMm;
      final double w = c.widthMm;
      doc.rect(cx - l / 2, cy - w / 2, l, w, layer: capLayer);
      final double r = c.pileDiameterMm / 2;
      for (final (double fx, double fy) in c.pileFractions) {
        doc.circle(
          cx - l / 2 + fx * l,
          cy - w / 2 + fy * w,
          r,
          layer: pileLayer,
        );
      }
      // The tag is the cap's own column code: a cap and its column carry one
      // name, so a rig and a column schedule cannot disagree about which cap is
      // which.
      doc.text(
        c.code,
        x: cx + l / 2 + 120,
        y: cy + w / 2 + 260,
        heightMm: 180,
        layer: _layerText,
      );
      // The two numbers the rig orders from, on the cap itself.
      doc.text(
        language.say(c.count == 1 ? '{0} pile \u03c6{1}' : '{0} piles \u03c6{1}', <String>[
          '${c.count}',
          c.pileDiameterMm.toStringAsFixed(0),
        ]),
        // Beside the cap's top-right corner, under its tag: a cap on the
        // bottom grid line has no room below it - the axis bubble is there.
        x: cx + l / 2 + 120,
        y: cy + w / 2 + 60,
        heightMm: 130,
        layer: _layerText,
      );
    }

    // The axes' own dimensions: the bays and the overall, outside the bubbles.
    final double below = minY - grid.axisRoomMm * 2.2;
    final double leftOf = minX - grid.axisRoomMm * 2.2;
    for (var i = 0; i + 1 < xs.length; i++) {
      doc.dimension(
        a: DxfPoint(xs[i], minY),
        b: DxfPoint(xs[i + 1], minY),
        axis: DxfDimAxis.x,
        lineAtMm: below,
        layer: _layerDims,
        textHeightMm: 130,
        arrowMm: 45,
      );
    }
    doc.dimension(
      a: DxfPoint(xs.first, minY),
      b: DxfPoint(xs.last, minY),
      axis: DxfDimAxis.x,
      lineAtMm: below - grid.axisRoomMm * 0.9,
      layer: _layerDims,
      textHeightMm: 130,
      arrowMm: 45,
    );
    for (var i = 0; i + 1 < ys.length; i++) {
      doc.dimension(
        a: DxfPoint(minX, ys[i]),
        b: DxfPoint(minX, ys[i + 1]),
        axis: DxfDimAxis.y,
        lineAtMm: leftOf,
        layer: _layerDims,
        textHeightMm: 130,
        arrowMm: 45,
      );
    }
    doc.dimension(
      a: DxfPoint(minX, ys.first),
      b: DxfPoint(minX, ys.last),
      axis: DxfDimAxis.y,
      lineAtMm: leftOf - grid.axisRoomMm * 0.9,
      layer: _layerDims,
      textHeightMm: 130,
      arrowMm: 45,
    );

    // The notes: what the sheet owes a reader, and nothing it cannot support.
    // Below the dimension chains, not across them: the chain of bays sits at
    // 2.2 rooms and the overall at 3.1, so the notes start past both.
    var noteY = minY - grid.axisRoomMm * 4.2;
    for (final String note in notes) {
      doc.text(
        note,
        x: xs.first,
        y: noteY,
        heightMm: 130,
        layer: _layerText,
      );
      noteY -= 320;
    }

    if (unplaced.isNotEmpty) {
      doc.text(
        language.say(
          '{0} cap(s) are designed and not on this plan: their code names no '
          'column in the model.',
          <String>['${unplaced.length}'],
        ),
        x: xs.first,
        y: noteY,
        heightMm: 130,
        layer: _layerText,
      );
    }
    return doc;
  }

  /// The sentences the plate prints under the plan.
  List<String> get notes => <String>[
    language.say(
      'Pile centres are the design\'s own, from the cap the engine checked.',
    ),
    language.say(
      'The spacing and the arrangement are practice: ECP 203 has no pile '
      'clause. The cap checks are the code\'s (6-7).',
    ),
    if (pileCapacityKn != null)
      language.say('Allowable capacity of one pile: {0} kN at the service load.',
          <String>[pileCapacityKn!.toStringAsFixed(0)]),
    if (foundingLevelMm != null)
      language.say('FOUNDING LEVEL: {0}', <String>[
        (foundingLevelMm! / 1000).toStringAsFixed(3),
      ]),
    language.say('All dimensions in millimetres unless noted otherwise.'),
  ];

  /// The cap codes the plan prints, so a test can hold the plan and the
  /// schedule to the same list.
  List<String> get tags => <String>[for (final PileCapOnPlan c in caps) c.code];
}

/// The width and height a plan of these caps needs, in millimetres, with the
/// grid's bubbles inside it: what the composer measures a plate against.
({double widthMm, double heightMm}) pilePlanExtent(
  BuildingModel model,
  List<PileCapOnPlan> caps,
) {
  final List<double> xs = gridLines(model.xSpans).map((double m) => m * 1000).toList();
  final List<double> ys = gridLines(model.ySpans).map((double m) => m * 1000).toList();
  final double room = const SheetGrid(xs: <double>[0], ys: <double>[0]).axisRoomMm * 2;
  var minX = xs.first, maxX = xs.last, minY = ys.first, maxY = ys.last;
  for (final PileCapOnPlan c in caps) {
    minX = math.min(minX, c.xM * 1000 - c.lengthMm / 2);
    maxX = math.max(maxX, c.xM * 1000 + c.lengthMm / 2);
    minY = math.min(minY, c.yM * 1000 - c.widthMm / 2);
    maxY = math.max(maxY, c.yM * 1000 + c.widthMm / 2);
  }
  return (
    widthMm: (maxX - minX) + room * 2,
    heightMm: (maxY - minY) + room * 2,
  );
}
