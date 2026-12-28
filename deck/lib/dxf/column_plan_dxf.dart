import 'dart:math' as math;

import '../engine/design/column/column_engine.dart';
import '../engine/design/model/building_model.dart';
import '../engine/design/model/model_footings.dart'
    show columnNumberIn, gridLines;
import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetLanguage;
import 'sheet_grid.dart';

// The column plan: every column where it stands on the building's grid, at the
// section the engine designed for it, tagged with the group its schedule row is
// keyed by.
//
// The tag is the binding, as on the foundation plan: a column with no row is a
// column poured from memory, and a row with no column is steel for a place
// nobody can find.
//
// The model carries no rotation, so every column is drawn square to the axes -
// and the sheet says so, because a rotated column drawn as if it were square is
// worse than a square one with a note that says it is square.
class ColumnPlanDxf {
  const ColumnPlanDxf({
    required this.model,
    required this.groups,
    this.language = SheetLanguage.english,
    this.projectName = '',
    this.date,
  });

  final BuildingModel model;

  /// The groups the column engine settled on, each with the code its schedule
  /// is keyed by: C1-G1 is column 1, group 1.
  final List<ColumnGroupResult> groups;

  final SheetLanguage language;
  final String projectName;
  final DateTime? date;

  static const String _layerOutline = 'outline';
  static const String _layerDims = 'dims';
  static const String _layerText = 'text';

  List<double> get axisXmm =>
      gridLines(model.xSpans).map((m) => m * 1000).toList();
  List<double> get axisYmm =>
      gridLines(model.ySpans).map((m) => m * 1000).toList();

  /// The group whose section this column is drawn at: the first group the
  /// column has, which is the one at its foot - the section a man sets out.
  ColumnGroupResult? groupFor(ColumnNode c) {
    final mine = RegExp(r'\d+').firstMatch(c.id);
    if (mine == null) return null;
    final n = int.parse(mine.group(0)!);
    for (final g in groups) {
      if (columnNumberIn(g.code) == n) return g;
    }
    return null;
  }

  /// The codes the plan prints, one per column: what a schedule row has to
  /// match.
  List<String> get tags => [
        for (final c in model.columns)
          if (groupFor(c) != null) groupFor(c)!.code,
      ];

  DxfDocument build({bool sheet = false}) {
    final doc = DxfDocument(
      title: 'COLUMN PLAN',
      paperWidthMm: 841,
      paperHeightMm: 594,
    );
    final xs = axisXmm;
    final ys = axisYmm;

    var minX = xs.first, maxX = xs.last, minY = ys.first, maxY = ys.last;
    for (final c in model.columns) {
      minX = math.min(minX, c.xM * 1000 - 400);
      maxX = math.max(maxX, c.xM * 1000 + 400);
      minY = math.min(minY, c.yM * 1000 - 400);
      maxY = math.max(maxY, c.yM * 1000 + 400);
    }
    final span = math.max(xs.last - xs.first, ys.last - ys.first);
    final grid = SheetGrid(
      xs: xs,
      ys: ys,
      textHeightMm: math.max(180, span / 60),
      bubbleMm: math.max(300, span / 45),
    );
    grid.draw(doc,
        around: (minX: minX, maxX: maxX, minY: minY, maxY: maxY),
        layer: _layerDims,
        textLayer: _layerText);

    for (final c in model.columns) {
      final g = groupFor(c);
      if (g == null) continue;
      final cx = c.xM * 1000;
      final cy = c.yM * 1000;
      final w = g.bMm;
      final h = g.hMm;
      doc.rect(cx - w / 2, cy - h / 2, w, h, layer: _layerOutline);
      doc.text(
        g.code,
        x: cx + w / 2 + 140,
        y: cy + h / 2 + 140,
        heightMm: math.max(180, span / 60),
        layer: _layerText,
      );
    }

    // What the plan assumes and cannot show: the model holds no rotation, so
    // every column is drawn square to the axes.
    doc.text(
      // One literal: cut at the line break it is two half-sentences, and the
      // dictionary holds the sentence.
      language.say('All columns are square to the axes: the model states no '
          'rotation'),
      x: xs.first,
      y: minY - grid.axisRoomMm * 2.4,
      heightMm: math.max(180, span / 60),
      layer: _layerText,
    );

    return doc;
  }
}
