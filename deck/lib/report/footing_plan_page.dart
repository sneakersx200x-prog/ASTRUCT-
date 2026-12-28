// The footing plan as page elements: the same marks the picture is made of,
// drawn by the page instead of a canvas.
//
// A plan that prints on an A3 sheet is read at A3. A picture of it softens at
// that size and cannot be picked, copied or searched, so the page draws the
// marks itself. The marks come from [FootingPlanPainter.geometry] and nowhere
// else: this file places them, it does not decide where they go.
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../painters/footing_plan_geometry.dart';
import '../painters/footing_plan_painter.dart';
import 'report_fonts.dart';

/// Points per millimetre, the page's own unit.
const double _ptPerMm = 72 / 25.4;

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
  final double heightMm = heightPt / _ptPerMm;
  // The picture's own layout: the plan takes the height less the dimension
  // under it, and the width follows the pad's proportions.
  final double planH = heightMm - FootingPlanGeometry.underMm - 3;
  final double planW = planH * plan.sizeBM / plan.sizeLM;
  final double paperW = planW + FootingPlanGeometry.sideMm + FootingPlanGeometry.padMm;
  final FootingPlanGeometry g = plan.geometry(paperW, heightMm);

  final double wPt = paperW * _ptPerMm;
  final double hPt = heightMm * _ptPerMm;

  return pw.SizedBox(
    width: wPt,
    height: hPt,
    child: pw.Stack(
      children: <pw.Widget>[
        pw.Positioned(
          left: 0,
          top: 0,
          child: pw.CustomPaint(
            size: PdfPoint(wPt, hPt),
            painter: (PdfGraphics canvas, PdfPoint size) {
              for (final SheetMark m in g.marks) {
                canvas
                  ..setColor(_ink(m.ink))
                  ..setLineWidth(sheetWeightMm(m.ink) * _ptPerMm);
                switch (m) {
                  case SheetLine():
                    canvas
                      ..moveTo(m.x1 * _ptPerMm, hPt - m.y1 * _ptPerMm)
                      ..lineTo(m.x2 * _ptPerMm, hPt - m.y2 * _ptPerMm)
                      ..strokePath();
                  case SheetCircle():
                    canvas
                      ..setFillColor(_ink(m.ink))
                      ..drawEllipse(m.cx * _ptPerMm, hPt - m.cy * _ptPerMm,
                          m.r * _ptPerMm, m.r * _ptPerMm);
                    if (m.filled) {
                      canvas.fillPath();
                    } else {
                      canvas.strokePath();
                    }
                  case SheetRect():
                    final double x = m.x * _ptPerMm;
                    final double y = hPt - m.y * _ptPerMm;
                    final double w = m.w * _ptPerMm;
                    final double h = m.h * _ptPerMm;
                    canvas
                      ..moveTo(x, y)
                      ..lineTo(x + w, y)
                      ..lineTo(x + w, y - h)
                      ..lineTo(x, y - h)
                      ..closePath()
                      ..strokePath();
                }
              }
            },
          ),
        ),
        for (final SheetLabel l in g.labels) _label(l, fonts, hPt, wPt),
      ],
    ),
  );
}

/// One number on the plan, placed where the geometry put it.
///
/// The label's own box is the width it may take: a number that wraps is a
/// number read wrong, so the box is the room the drawing gives it.
pw.Widget _label(SheetLabel l, ReportFonts fonts, double hPt, double wPt) {
  final double size = l.sizeMm * _ptPerMm;
  // The box comes from the one conversion every backend uses; this file only
  // turns millimetres into points.
  final ({double left, double top, double width, double height}) box =
      labelBoxMm(l, paperW: wPt / _ptPerMm);
  final double width = box.width * _ptPerMm;
  final double x = box.left * _ptPerMm;
  final double y = box.top * _ptPerMm;
  return pw.Positioned(
    left: x.clamp(0, wPt),
    top: y.clamp(0, hPt),
    child: pw.SizedBox(
      width: width,
      child: pw.Text(
        l.text,
        textAlign: switch (l.align) {
          SheetLabelAlign.bottomCentre => pw.TextAlign.center,
          SheetLabelAlign.topCentre => pw.TextAlign.center,
          SheetLabelAlign.centreLeft => pw.TextAlign.left,
          SheetLabelAlign.centre => pw.TextAlign.center,
        },
        style: pw.TextStyle(
          font: fonts.latin,
          fontSize: size,
          color: PdfColors.black,
          background: l.clearBehind ? pw.BoxDecoration(color: PdfColors.white) : null,
        ),
      ),
    ),
  );
}

PdfColor _ink(SheetInk ink) => switch (ink) {
      SheetInk.outline => PdfColors.black,
      SheetInk.mesh => const PdfColor.fromInt(0xFF2E7D32),
      SheetInk.band => const PdfColor.fromInt(0xFF666666),
      SheetInk.hatch => const PdfColor.fromInt(0xFF999999),
      SheetInk.thin => const PdfColor.fromInt(0xFF666666),
      SheetInk.bar => const PdfColor.fromInt(0xFFC62828),
    };
