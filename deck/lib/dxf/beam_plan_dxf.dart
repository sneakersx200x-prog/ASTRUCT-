import 'dart:math' as math;

import '../engine/design/model/building_model.dart';
import '../engine/design/model/model_footings.dart' show gridLines;
import 'dxf_document.dart';
import 'sheet_frame.dart' show SheetLanguage;
import 'sheet_grid.dart';

// The beam plan: every beam line where it runs on the building's grid, at the
// width it is poured at and the depth it was designed to, with its own name on
// it.
//
// The depths are handed in from the design - a line with no design prints "no
// depth designed" and not a section - so the plan and the beam's own sheet
// cannot disagree about a beam. A plan that draws every line at one section is
// a plan a man sets out from and a fixer pours wrong.
class BeamPlanDxf {
  const BeamPlanDxf({
    required this.model,
    required this.depthsMm,
    this.widthMm = 250,
    this.language = SheetLanguage.english,
    this.projectName = '',
    this.date,
  });

  final BuildingModel model;

  /// The depth each line was designed to, mm, keyed by the line's own name.
  /// A line missing from this map has no design, and the plan says so instead
  /// of drawing a section nobody chose.
  final Map<String, double> depthsMm;

  /// The width every beam is poured at, from the model: the engine carries one
  /// beam width, and a plan that printed a second one would be a second source.
  final double widthMm;

  final SheetLanguage language;
  final String projectName;
  final DateTime? date;

  static const String layerOutline = 'A-BEAM-OUTLINE';
  static const String layerDims = 'A-BEAM-DIM';
  static const String layerText = 'A-BEAM-NOTES';

  List<double> get axisXmm =>
      gridLines(model.xSpans).map((double m) => m * 1000).toList();
  List<double> get axisYmm =>
      gridLines(model.ySpans).map((double m) => m * 1000).toList();

  /// The line the plan labels, as a man reads it: the line's name and the
  /// section it is poured at, or the fact that it has none.
  String labelFor(BeamLine line) {
    final double? d = depthsMm[line.name];
    return d == null
        ? '${line.name}  NO DEPTH DESIGNED'
        : '${line.name}  ${widthMm.round()} x ${d.round()}';
  }

  /// Where a line runs, in drawing units: (x1, y1, x2, y2).
  List<double> extentOf(BeamLine line) {
    final List<double> xs = axisXmm;
    final List<double> ys = axisYmm;
    double start = double.infinity;
    double end = -double.infinity;
    for (final BeamNode b in line.beams) {
      start = math.min(start, b.startM);
      end = math.max(end, b.startM + b.spanM);
    }
    if (!start.isFinite || !end.isFinite) return <double>[0, 0, 0, 0];
    final double at = line.alongX
        ? (line.gridIndex < ys.length ? ys[line.gridIndex] : 0)
        : (line.gridIndex < xs.length ? xs[line.gridIndex] : 0);
    return line.alongX
        ? <double>[start * 1000, at, end * 1000, at]
        : <double>[at, start * 1000, at, end * 1000];
  }

  DxfDocument build({bool sheet = true}) {
    final DxfDocument doc = DxfDocument(
      title: 'BEAM PLAN',
      paperWidthMm: 841,
      paperHeightMm: 594,
    );
    doc.layer(layerOutline, 7, lineWeightMm: 0.35);
    doc.layer(layerDims, 7, lineWeightMm: 0.13);
    doc.layer(layerText, 7, lineWeightMm: 0.18);

    final List<double> xs = axisXmm;
    final List<double> ys = axisYmm;
    final double span = math.max(xs.last - xs.first, ys.last - ys.first);
    final double textH = math.max(180, span / 60);

    double minX = xs.first, maxX = xs.last, minY = ys.first, maxY = ys.last;
    for (final BeamLine l in model.beamLines) {
      final List<double> e = extentOf(l);
      minX = math.min(minX, math.min(e[0], e[2]));
      maxX = math.max(maxX, math.max(e[0], e[2]));
      minY = math.min(minY, math.min(e[1], e[3]));
      maxY = math.max(maxY, math.max(e[1], e[3]));
    }

    SheetGrid(
      xs: xs,
      ys: ys,
      textHeightMm: textH,
      bubbleMm: math.max(300, span / 45),
    ).draw(
      doc,
      around: (minX: minX, maxX: maxX, minY: minY, maxY: maxY),
      layer: layerDims,
      textLayer: layerText,
    );

    // The columns, so a beam's end lands on something: the model's own side,
    // drawn as the square it is.
    final double side = model.columnSideM * 1000;
    for (final ColumnNode c in model.columns) {
      doc.rect(
        c.xM * 1000 - side / 2,
        c.yM * 1000 - side / 2,
        side,
        side,
        layer: layerOutline,
      );
    }

    // The beams: two lines at the poured width, and the line's own label.
    final double half = widthMm / 2;
    for (final BeamLine line in model.beamLines) {
      final List<double> e = extentOf(line);
      if (line.alongX) {
        doc.line(e[0], e[1] - half, e[2], e[3] - half, layer: layerOutline);
        doc.line(e[0], e[1] + half, e[2], e[3] + half, layer: layerOutline);
      } else {
        doc.line(e[0] - half, e[1], e[2] - half, e[3], layer: layerOutline);
        doc.line(e[0] + half, e[1], e[2] + half, e[3], layer: layerOutline);
      }
      // The label sits on the line's middle, clear of it, and it is the line's
      // own name: two bands of one line are two members and read as two.
      final double mx = (e[0] + e[2]) / 2;
      final double my = (e[1] + e[3]) / 2;
      doc.text(
        labelFor(line),
        x: line.alongX ? mx : mx + half + textH,
        y: line.alongX ? my + half + textH : my,
        heightMm: textH,
        layer: layerText,
        rotationDeg: line.alongX ? 0 : 90,
      );
    }

    // The two overall dimensions, so the plan is readable without the grid.
    doc.dimension(
      a: DxfPoint(xs.first, ys.first),
      b: DxfPoint(xs.last, ys.first),
      axis: DxfDimAxis.x,
      lineAtMm: ys.first - 900,
      layer: layerDims,
    );
    doc.dimension(
      a: DxfPoint(xs.first, ys.first),
      b: DxfPoint(xs.first, ys.last),
      axis: DxfDimAxis.y,
      lineAtMm: xs.first - 900,
      layer: layerDims,
    );

    doc.text(
      '${model.beamLines.length} beam lines · beams ${widthMm.round()} mm wide · '
      'depths from the beam design',
      x: minX,
      y: maxY + 1200,
      heightMm: textH,
      layer: layerText,
    );
    return doc;
  }
}
