// A drawing's marks, drawn by the page.
//
// One backend for every drawing that is authored as marks: the marks come from
// the drawing's own geometry, this file only turns millimetres into points and
// places the words. A drawing that needs its own layout adds a geometry file,
// not another renderer.
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../painters/sheet_marks.dart';
import 'arabic_shape.dart';
import 'report_fonts.dart';

/// Points per millimetre, the page's own unit.
const double ptPerMm = 72 / 25.4;

/// The marks as page elements, on a page of [widthMm] x [heightMm].
pw.Widget sheetDrawing({
  required List<SheetMark> marks,
  required List<SheetLabel> labels,
  required ReportFonts fonts,
  required double widthMm,
  required double heightMm,
  Map<SheetInk, PdfColor> ink = const <SheetInk, PdfColor>{},
}) {
  final double wPt = widthMm * ptPerMm;
  final double hPt = heightMm * ptPerMm;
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
              for (final SheetMark m in marks) {
                final PdfColor colour = ink[m.ink] ?? defaultInk(m.ink);
                canvas
                  ..setColor(colour)
                  ..setLineWidth(sheetWeightMm(m.ink) * ptPerMm);
                switch (m) {
                  case SheetLine():
                    canvas
                      ..moveTo(m.x1 * ptPerMm, hPt - m.y1 * ptPerMm)
                      ..lineTo(m.x2 * ptPerMm, hPt - m.y2 * ptPerMm)
                      ..strokePath();
                  case SheetRect():
                    final double x = m.x * ptPerMm;
                    final double y = hPt - m.y * ptPerMm;
                    final double w = m.w * ptPerMm;
                    final double h = m.h * ptPerMm;
                    canvas
                      ..moveTo(x, y)
                      ..lineTo(x + w, y)
                      ..lineTo(x + w, y - h)
                      ..lineTo(x, y - h)
                      ..closePath()
                      ..strokePath();
                  case SheetCircle():
                    canvas.drawEllipse(m.cx * ptPerMm, hPt - m.cy * ptPerMm,
                        m.r * ptPerMm, m.r * ptPerMm);
                    if (m.filled) {
                      canvas
                        ..setFillColor(colour)
                        ..fillPath();
                    } else {
                      canvas.strokePath();
                    }
                }
              }
            },
          ),
        ),
        for (final SheetLabel l in labels)
          _label(l, fonts, hPt, widthMm),
      ],
    ),
  );
}

/// The colours a drawing uses when the caller names none.
PdfColor defaultInk(SheetInk ink) => switch (ink) {
      SheetInk.outline => PdfColors.black,
      SheetInk.thin => const PdfColor.fromInt(0xFF666666),
      SheetInk.mesh => const PdfColor.fromInt(0xFF2E7D32),
      SheetInk.band => const PdfColor.fromInt(0xFF666666),
      SheetInk.hatch => const PdfColor.fromInt(0xFF999999),
      SheetInk.bar => const PdfColor.fromInt(0xFFC62828),
    };

/// One number, in the box the geometry gave it.
pw.Widget _label(SheetLabel l, ReportFonts fonts, double hPt, double widthMm) {
  final double size = l.sizeMm * ptPerMm;
  // A drawing's words are in the sheet's language, so a label can be Arabic.
  // A label that is Arabic only is shaped here, because the writer neither
  // joins letters nor orders them; a label that mixes the two arrives already
  // composed by its writer (a Latin bar call with the face word shaped into
  // it), and shaping it again would reorder the Latin run.
  // The shaped forms are what the sheet actually sets, and they live in the
  // presentation blocks, not in U+0600-06FF: a test for the base block alone
  // sent a shaped word to the Latin face and the page printed boxes.
  final bool arabic = RegExp(
    r'[\u0600-\u06FF\uFB50-\uFDFF\uFE70-\uFEFF]',
  ).hasMatch(l.text);
  final bool mixed = RegExp(r'[A-Za-z]').hasMatch(l.text);
  final String text = arabic && !mixed ? shapeArabic(l.text) : l.text;
  final ({double left, double top, double width, double height}) box =
      labelBoxMm(l, paperW: widthMm);
  return pw.Positioned(
    left: (box.left * ptPerMm).clamp(0, widthMm * ptPerMm),
    top: (box.top * ptPerMm).clamp(0, hPt),
    child: pw.SizedBox(
      width: box.width * ptPerMm,
      child: pw.Text(
        text,
        textAlign: switch (l.align) {
          SheetLabelAlign.bottomCentre => pw.TextAlign.center,
          SheetLabelAlign.topCentre => pw.TextAlign.center,
          SheetLabelAlign.centreLeft => pw.TextAlign.left,
          SheetLabelAlign.centreRight => pw.TextAlign.right,
          SheetLabelAlign.centre => pw.TextAlign.center,
        },
        style: pw.TextStyle(
          font: arabic ? fonts.arabic : fonts.latin,
          fontSize: size,
          color: PdfColors.black,
          background:
              l.clearBehind ? pw.BoxDecoration(color: PdfColors.white) : null,
        ),
      ),
    ),
  );
}
