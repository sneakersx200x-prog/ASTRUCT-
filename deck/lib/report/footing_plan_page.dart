// The footing plan as page elements.
//
// The plan is one of the drawings that are authored twice, so the marks come
// from its own geometry and the page draws them through the one drawing
// backend. Nothing here decides where anything goes: a page that lays out its
// own drawing is a second drawing.
import 'package:pdf/widgets.dart' as pw;

import '../painters/footing_plan_geometry.dart';
import '../painters/footing_plan_painter.dart';
import 'report_fonts.dart';
import 'sheet_drawing_page.dart';

/// The plan, at the paper height the sheet gives it.
///
/// The size is the picture's own: the plan keeps its proportions, and the
/// dimensions beside it are part of the box. A caller that has less height gets
/// a smaller plan, not a squashed one.
pw.Widget footingPlanWidget({
  required ReportFonts fonts,
  required FootingPlanPainter plan,
  required double heightPt,
}) {
  final double heightMm = heightPt / ptPerMm;
  final double planH = heightMm - FootingPlanGeometry.underMm - 3;
  final double planW = planH * plan.sizeBM / plan.sizeLM;
  final double paperW =
      planW + FootingPlanGeometry.sideMm + FootingPlanGeometry.padMm;
  final FootingPlanGeometry g = plan.geometry(paperW, heightMm);
  return sheetDrawing(
    marks: g.marks,
    labels: g.labels,
    fonts: fonts,
    widthMm: paperW,
    heightMm: heightMm,
  );
}
