import 'dart:math' as math;

import '../engine/design/model/building_model.dart';
import '../engine/design/model/model_footings.dart';
import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetLanguage;
import 'sheet_grid.dart';

// The foundation plan: where every pad stands on the building's own grid, what
// size it is, and which row of the schedule it is.
//
// The plan does not carry the reinforcement. Twelve pads each with its bars
// written on it is a sheet nobody reads; a pad with a tag and a schedule row
// with the same tag is a sheet a man sets out and orders steel from.
//
// The tag is the binding. A pad whose tag is not in the schedule is a pad a
// fixer pours from memory, and a schedule row with no pad on the plan is steel
// ordered for a place nobody can find. Both are the same defect seen from two
// sides, and the test reads the written file for both.
class FoundationPlanDxf {
  const FoundationPlanDxf({
    required this.model,
    required this.pads,
    this.unplaced = const [],
    this.projectName = '',
    this.date,
    this.language = SheetLanguage.english,
    this.excavationLevelMm,
    this.foundationLevelMm,
    this.noPadsReasons = const [],
  });

  final BuildingModel model;

  /// The pads the resolver placed, one per footing the engine designed.
  final List<FootingNode> pads;

  /// The footings the resolver could not place: designed, and with no column
  /// where their code says they stand. They are named on the sheet, not drawn.
  final List<UnplacedFooting> unplaced;

  final String projectName;
  final DateTime? date;
  final SheetLanguage language;

  /// The levels the engine states, or null when it states none. A level written
  /// on a drawing is read at the excavation; a level this build does not have is
  /// not printed and not guessed.
  final double? excavationLevelMm;
  final double? foundationLevelMm;

  /// Why this plan carries no pad, in the engine's own words: the reasons the
  /// design gave for placing none.
  ///
  /// The grid, the dimensions and the levels are all drawn from the model, so
  /// they print the same whether twelve pads were designed or none. A sheet
  /// that stays silent about an empty set is a sheet that reads as a finished
  /// foundation plan with nothing on it, and no reader can tell "twelve pads
  /// are here" from "the design placed none".
  final List<String> noPadsReasons;

  static const String _layerDims = 'dims';
  static const String _layerText = 'text';

  /// The layer the pad is drawn on, and the one the column on it is drawn on.
  /// Public because two shapes share a pad's centre, so a reader counting
  /// shapes at a centre has to say which one it is counting.
  static const String padLayer = 'outline';
  static const String columnLayer = 'column';

  /// The axis positions in millimetres, from the model's spans.
  List<double> get axisXmm => gridLines(model.xSpans).map((m) => m * 1000).toList();
  List<double> get axisYmm => gridLines(model.ySpans).map((m) => m * 1000).toList();

  DxfDocument build({bool sheet = false}) {
    final doc = DxfDocument(
      title: language.say('FOUNDATION PLAN'),
      paperWidthMm: 841,
      paperHeightMm: 594,
    );
    final xs = axisXmm;
    final ys = axisYmm;

    // The grid first: everything else is placed against it, and a pad drawn
    // before its axes is a pad whose axes were moved to suit it.
    // The grid's words are set from the plan's own size, so they print at a
    // readable height at whatever scale the plate is drawn: a plan of a 15 m
    // building at 1:100 needs its letters a sixtieth of the plan, not a fixed
    // 180 units that prints at 1.8 mm.
    final span = math.max(xs.last - xs.first, ys.last - ys.first);
    final grid = SheetGrid(
      xs: xs,
      ys: ys,
      textHeightMm: math.max(180, span / 60),
      bubbleMm: math.max(300, span / 45),
      // The room the axes run past the plan: the bubble, the chain inside it,
      // and the gap between them. A fixed 320 held the bubble but left the
      // chain at the bubble's centre.
      axisRoomMm: math.max(300, span / 45) * 4,
    );
    // The plan's own bounds: the axes and the pads, and no more. The grid runs a
    // fixed distance past this, so a plan on a large sheet does not draw its
    // axes across the white.
    var minX = xs.first, maxX = xs.last, minY = ys.first, maxY = ys.last;
    for (final p in pads) {
      minX = math.min(minX, p.xM * 1000 - p.widthM * 500);
      maxX = math.max(maxX, p.xM * 1000 + p.widthM * 500);
      minY = math.min(minY, p.yM * 1000 - p.lengthM * 500);
      maxY = math.max(maxY, p.yM * 1000 + p.lengthM * 500);
    }
    grid.draw(doc,
        around: (minX: minX, maxX: maxX, minY: minY, maxY: maxY),
        layer: _layerDims,
        textLayer: _layerText);

    // The pads, each on its own centre, at the size the engine designed, with
    // the column it stands under drawn inside it and its own size written on
    // it. A pad that carries neither is a rectangle a man cannot set out: the
    // schedule says what steel goes in it and nothing says where it goes.
    for (final p in pads) {
      final cx = p.xM * 1000;
      final cy = p.yM * 1000;
      final w = p.widthM * 1000;
      final l = p.lengthM * 1000;
      doc.rect(cx - w / 2, cy - l / 2, w, l, layer: padLayer);
      // The column, at its own section and on the pad's own centre. It is the
      // one thing on this sheet the pad is positioned by, and it is drawn only
      // when the design stated it: a section nobody entered is not a guess.
      final cb = p.columnBMm;
      final ch = p.columnHMm;
      if (cb != null && ch != null && cb > 0 && ch > 0) {
        doc.rect(cx - cb / 2, cy - ch / 2, cb, ch, layer: columnLayer);
      }
      // The pad's own size, on the pad. The schedule's row is where the steel
      // is read; this is where the size is read, and the sheet's note says every
      // dimension is in millimetres unless it says otherwise.
      doc.dimension(
        a: DxfPoint(cx - w / 2, cy - l / 2),
        b: DxfPoint(cx + w / 2, cy - l / 2),
        axis: DxfDimAxis.x,
        lineAtMm: cy - l / 2 - 240,
        layer: _layerDims,
        textHeightMm: 110,
        arrowMm: 40,
      );
      doc.dimension(
        a: DxfPoint(cx - w / 2, cy - l / 2),
        b: DxfPoint(cx - w / 2, cy + l / 2),
        axis: DxfDimAxis.y,
        lineAtMm: cx - w / 2 - 240,
        layer: _layerDims,
        textHeightMm: 110,
        arrowMm: 40,
      );
      // The tag names the schedule row, not the steel: a tag is read at the pad
      // and the steel is read off the row it names. Pads of one size carry one
      // tag, because they are one row.
      doc.text(
        typeCodes[pads.indexOf(p)],
        x: cx + w / 2 + 120,
        y: cy + l / 2 + 120,
        heightMm: 180,
        layer: _layerText,
      );
    }

    // A plan with no pad says so, in the design's own words.
    //
    // Everything below is drawn from the model - the axes, their distances, the
    // levels - and prints identically on a plan of twelve pads and on a plan
    // where the engine refused and placed none. The one thing that differs is
    // the pads, and their absence is the quietest thing on the sheet: no
    // rectangle, no tag, no row. So it is stated, boxed, in the middle of the
    // drawing area, where a man reading the sheet is already looking.
    if (pads.isEmpty) {
      final reasons = noPadsReasons.isEmpty
          ? <String>[
              language.say('the design placed no footing and gave no reason'),
            ]
          : noPadsReasons;
      final lines = <String>[
        language.say('NO FOOTINGS ARE DRAWN ON THIS PLAN'),
        ...reasons,
      ];
      final lineH = math.max(260.0, span / 45);
      final wrapped = <String>[
        for (final line in lines) ..._wrap(line, 62),
      ];
      final boxW = (xs.last - xs.first) * 0.9;
      final boxH = lineH * (wrapped.length + 1);
      final cx = (xs.first + xs.last) / 2;
      final cy = (ys.first + ys.last) / 2;
      doc.rect(cx - boxW / 2, cy - boxH / 2, boxW, boxH, layer: padLayer);
      var ty = cy + boxH / 2 - lineH;
      for (final line in wrapped) {
        doc.text(line,
            x: cx,
            y: ty,
            heightMm: lineH * 0.7,
            layer: _layerText,
            align: DxfAlign.centre);
        ty -= lineH;
      }
    }

    // The axes' own dimensions: the bays and the overall. A plan whose only
    // distances are the pads' sizes is a plan a man cannot set out, and the
    // note on the sheet says every dimension is in millimetres - which is a
    // promise this is the only place that keeps.
    // Outside the bubbles, not across them: the grid draws its axis bubbles at
    // the ends of the axes, and a chain at 1.4 of the room ran through them -
    // the numbers sat on the circles. 2.2 clears a bubble's centre and radius.
    // The chains sit *inside* the axis bubbles, not past them.
    //
    // A chain outside the bubbles draws an extension line up through the bubble
    // at each axis, and the guard found exactly that on this sheet: every axis
    // number - 1, 2, 3, 4, A, B, C - crossed by a dimension line, and the
    // overall 15000 crossing the bay chain's own line. Drafting puts the chain
    // between the plan and the bubble; the bubble is the last thing on the axis.
    // The bays nearest the drawing, the overall chain outside them, and the
    // bubbles furthest out: the order a draughtsman sets them in, and the only
    // order where neither chain crosses a bubble and neither crosses the other.
    final below = minY - grid.axisRoomMm * 0.35;
    final leftOf = minX - grid.axisRoomMm * 0.35;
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
      lineAtMm: below - grid.axisRoomMm * 0.25,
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
      lineAtMm: leftOf - grid.axisRoomMm * 0.25,
      layer: _layerDims,
      textHeightMm: 130,
      arrowMm: 45,
    );

    // What the plan does not carry, said in words: a sheet that stays silent
    // about a footing it could not place reads as a sheet that has them all.
    if (unplaced.isNotEmpty) {
      final note = language.say(
        '{0} footing(s) are designed and not on this plan: their code names no '
        'column in the model. They are in the schedule with the reason.',
        <String>['${unplaced.length}'],
      );
      doc.text(note,
          x: xs.first,
          y: minY - grid.axisRoomMm * 1.6,
          heightMm: 130,
          layer: _layerText);
    }

    // The levels the engine states, and nothing else.
    var levelY = minY - grid.axisRoomMm * 2.4;
    for (final pair in [
      ('EXCAVATION LEVEL', excavationLevelMm),
      ('FOUNDATION LEVEL', foundationLevelMm),
    ]) {
      final v = pair.$2;
      if (v == null) continue;
      doc.text(
        language.say('{0}: {1}', [language.say(pair.$1), (v / 1000).toStringAsFixed(3)]),
        x: xs.first,
        y: levelY,
        heightMm: 150,
        layer: _layerText,
      );
      levelY -= 320;
    }

    return doc;
  }

  /// The type code of each pad: the code of the first pad of its size.
  ///
  /// Twelve pads are not twelve rows. Pads of one size are one row - a man
  /// setting out reads the same number on every pad of that size, and the
  /// schedule carries one set of bars for them. A pad whose size no other pad
  /// shares is a type of one.
  Map<String, String> get typeOf {
    final codes = typeCodes;
    return <String, String>{
      for (var i = 0; i < pads.length; i++) pads[i].id: codes[i],
    };
  }

  /// The type code of each pad, one entry per pad and in the pads' own order.
  ///
  /// The code is the pad's own name while that name still names one type. Two
  /// pads that carry one name and two sizes are two types - the depth is what
  /// the bars and the concrete are read at - so the second one gets a suffix.
  /// The map this replaced was keyed by the pad's name, so the second pad kept
  /// the first one's entry, both printed the same tag, and the steel of one was
  /// read off the row of the other.
  List<String> get typeCodes {
    String sizeOf(FootingNode p) =>
        '${p.widthM.toStringAsFixed(2)}x${p.lengthM.toStringAsFixed(2)}'
        'x${p.depthM.toStringAsFixed(2)}';
    final codeOfSize = <String, String>{};
    final taken = <String>{};
    final out = <String>[];
    for (final p in pads) {
      final String size = sizeOf(p);
      final String? known = codeOfSize[size];
      if (known != null) {
        out.add(known);
        continue;
      }
      // One name, two types: the first keeps the name, the next is suffixed in
      // the order the pads come, which is the order the plan draws them.
      String code = p.id;
      var n = 0;
      while (!taken.add(code)) {
        n++;
        code = '${p.id}${String.fromCharCode(0x60 + n)}';
      }
      codeOfSize[size] = code;
      out.add(code);
    }
    return out;
  }

  /// The distinct types on the plan, in the order they first appear, each with
  /// how many pads carry it: what the schedule has to have one of each.
  /// The distinct types on the plan, in the order they first appear, each with
  /// how many pads carry it and the codes of those pads: a schedule row that
  /// names its type and not its members is a row nobody can check against the
  /// plan, and the members are the only place the two meet.
  List<({String code, int count, List<String> codes})> get types {
    // By pad, not by name: two pads of one name and two depths are two types,
    // and a map keyed by the name cannot hold both.
    final codes = typeCodes;
    final members = <String, List<String>>{};
    for (var i = 0; i < pads.length; i++) {
      members.putIfAbsent(codes[i], () => <String>[]).add(pads[i].id);
    }
    return [
      for (final e in members.entries)
        (code: e.key, count: e.value.length, codes: List.unmodifiable(e.value)),
    ];
  }

  /// The codes the plan prints, one per pad: the type it belongs to, so a pad
  /// and its row carry one number between them.
  List<String> get tags => typeCodes;


  /// A sentence cut into lines a plate can read: the DXF writer has no wrap, and
  /// a 200-character note set on one line runs off the paper.
  static List<String> _wrap(String s, int max) {
    final words = s.split(RegExp(r'\s+'));
    final out = <String>[];
    var line = '';
    for (final w in words) {
      if (w.isEmpty) continue;
      if (line.isEmpty) {
        line = w;
      } else if (line.length + 1 + w.length <= max) {
        line = '$line $w';
      } else {
        out.add(line);
        line = w;
      }
    }
    if (line.isNotEmpty) out.add(line);
    return out;
  }

  /// The room the grid keeps outside the last axis, so a caller laying out a
  /// dimension chain knows where the axes begin.
  static double roomFor(SheetGrid grid) => grid.axisRoomMm;
}

/// The width and height a plan of these pads needs, in millimetres, with the
/// grid's bubbles inside it: what the composer measures a plate against.
({double widthMm, double heightMm}) planExtent(
  BuildingModel model,
  List<FootingNode> pads,
) {
  final xs = gridLines(model.xSpans).map((m) => m * 1000).toList();
  final ys = gridLines(model.ySpans).map((m) => m * 1000).toList();
  final room = const SheetGrid(xs: [0], ys: [0]).axisRoomMm * 2;
  var minX = xs.first, maxX = xs.last, minY = ys.first, maxY = ys.last;
  for (final p in pads) {
    minX = math.min(minX, p.xM * 1000 - p.widthM * 500);
    maxX = math.max(maxX, p.xM * 1000 + p.widthM * 500);
    minY = math.min(minY, p.yM * 1000 - p.lengthM * 500);
    maxY = math.max(maxY, p.yM * 1000 + p.lengthM * 500);
  }
  return (widthMm: (maxX - minX) + room * 2, heightMm: (maxY - minY) + room * 2);
}
