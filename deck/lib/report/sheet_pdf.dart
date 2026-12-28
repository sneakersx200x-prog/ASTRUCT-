// The plate as a PDF page: one A3 landscape page per shop sheet, placed and
// not flowed.
//
// Everything on the page has a place before the page is built, so a longer
// note cannot push the schedule down or the title block off the sheet. The
// geometry comes from [ShopSheet] and nowhere else: the DXF is written from the
// same list of marks, so a line on the paper and a line in the file are the
// same line.
import 'dart:math' as math;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'drawing_palette.dart';
import 'arabic_shape.dart';
import 'report_fonts.dart';
import 'shop_sheet.dart';

/// A shop sheet as a page at its own paper size.
pw.Page shopSheetPage({
  required ShopSheet sheet,
  required ReportFonts fonts,
  PdfColor ink = DrawingPalette.ink,
}) {
  const mm = PdfPageFormat.mm;
  final wPt = sheet.w * mm;
  final hPt = sheet.h * mm;
  return pw.Page(
    pageFormat: PdfPageFormat(wPt, hPt, marginAll: 0),
    build: (context) => pw.Stack(
      children: [
        pw.Positioned(
          left: 0,
          top: 0,
          child: pw.CustomPaint(
            size: PdfPoint(wPt, hPt),
            painter: (canvas, size) => _paint(canvas, sheet, ink),
          ),
        ),
        ..._labels(sheet, fonts, ink),
      ],
    ),
  );
}

/// Every line, circle, arc and filled shape on the sheet.
void _paint(PdfGraphics g, ShopSheet sheet, PdfColor ink) {
  const mm = PdfPageFormat.mm;
  PdfPoint at(double x, double y) => PdfPoint(x * mm, y * mm);

  for (final e in sheet.entities) {
    switch (e) {
      case ShopLine():
        final a = at(e.x1, e.y1);
        final b = at(e.x2, e.y2);
        g
          ..setColor(ink)
          ..setLineWidth(e.weightMm * mm)
          ..moveTo(a.x, a.y)
          ..lineTo(b.x, b.y)
          ..strokePath();
      case ShopPolyline():
        if (e.points.isEmpty) continue;
        final p0 = at(e.points.first.x, e.points.first.y);
        g
          ..setColor(ink)
          ..setLineWidth(e.weightMm * mm)
          ..moveTo(p0.x, p0.y);
        for (final p in e.points.skip(1)) {
          final q = at(p.x, p.y);
          g.lineTo(q.x, q.y);
        }
        if (e.closed) {
          g
            ..lineTo(p0.x, p0.y)
            ..closePath();
        }
        g.strokePath();
      case ShopCircle():
        final c = at(e.cx, e.cy);
        g
          ..setColor(ink)
          ..setLineWidth(e.weightMm * mm)
          ..drawEllipse(c.x, c.y, e.r * mm, e.r * mm);
        if (e.filled) {
          g
            ..setFillColor(ink)
            ..fillPath();
        } else {
          g.strokePath();
        }
      case ShopArc():
        final c = at(e.cx, e.cy);
        final r = e.r * mm;
        // pdf has no arc: it is walked in short chords, which at a sheet's
        // size is a curve to the eye and a polyline in the file.
        final steps = 16;
        final a0 = e.startDeg * 3.141592653589793 / 180;
        final a1 = e.endDeg * 3.141592653589793 / 180;
        g
          ..setColor(ink)
          ..setLineWidth(e.weightMm * mm)
          ..moveTo(c.x + r * _cos(a0), c.y + r * _sin(a0));
        for (var i = 1; i <= steps; i++) {
          final a = a0 + (a1 - a0) * i / steps;
          g.lineTo(c.x + r * _cos(a), c.y + r * _sin(a));
        }
        g.strokePath();
      case ShopSolid():
        final a = at(e.a.x, e.a.y);
        final b = at(e.b.x, e.b.y);
        final c = at(e.c.x, e.c.y);
        g
          ..setColor(ink)
          ..setFillColor(ink)
          ..moveTo(a.x, a.y)
          ..lineTo(b.x, b.y)
          ..lineTo(c.x, c.y);
        if (e.d != null) {
          final d = at(e.d!.x, e.d!.y);
          g.lineTo(d.x, d.y);
        }
        g
          ..closePath()
          ..fillPath();
      case ShopText():
        break; // written as widgets, see _labels
    }
  }
}

// dart:math is the one trigonometry in the app; a series here would be a
// second answer to the same question.
double _cos(double a) => math.cos(a);
double _sin(double a) => math.sin(a);

/// Every word on the sheet, placed where the model put it.
///
/// A word is a widget and not a canvas call: the font the deck bundles is a
/// widget font, and a canvas needs a font bound to the document. Placing the
/// text as a widget keeps one font path for the whole report.

/// How wide a line is, per character class rather than one number for every
/// letter: 0.55 of the height is short for capitals, and "AS SHOWN" wrapped in
/// a box 1.4 mm too narrow.
double _advance(String s, double size) {
  var w = 0.0;
  for (final r in s.runes) {
    if (r == 0x20) {
      w += 0.28;
    } else if (r >= 0x30 && r <= 0x39) {
      w += 0.56;
    } else if (r >= 0x41 && r <= 0x5A) {
      w += 0.68;
    } else if (r >= 0x61 && r <= 0x7A) {
      w += 0.53;
    } else if (r >= 0xFE70 && r <= 0xFEFF) {
      // Presentation forms. At 0.40 this was under the 0.55 the sheet's own
      // wrapper assumes, so a right-aligned Arabic line was placed further
      // right than it was measured and printed over the frame.
      w += 0.56;
    } else {
      w += 0.50;
    }
  }
  return w * size;
}

/// True when the string carries an Arabic letter, in either its base block or
/// its presentation forms.
bool _hasArabic(String s) => s.runes.any(
      (r) => (r >= 0x0600 && r <= 0x06FF) || (r >= 0xFE70 && r <= 0xFEFF),
    );

/// True when the string still holds base Arabic letters, which is the only
/// case that needs shaping: a line already in presentation forms is in them.
bool _unshaped(String s) => s.runes.any((r) => r >= 0x0600 && r <= 0x06FF);

List<pw.Widget> _labels(ShopSheet sheet, ReportFonts fonts, PdfColor ink) {
  const mm = PdfPageFormat.mm;
  final out = <pw.Widget>[];
  for (final e in sheet.entities) {
    if (e is! ShopText) continue;
    final size = e.heightMm * mm;
    // The flag is what the sheet's writer set; a string that carries Arabic
    // letters is Arabic whether the flag was set or not, and the face and the
    // shaping both follow the letters rather than the flag.
    final arabic = e.arabic || _hasArabic(e.text);
    // Stored letters, not presentation forms: the writer is not consistent
    // about shaping before it hands the string over, so the page shapes the
    // one it can still recognise and leaves a shaped line alone.
    final body = _unshaped(e.text) ? shapeArabic(e.text) : e.text;
    // The width a face will take is not measured here: an estimate of 0.55 of
    // the height per character is what the sheet's own wrapping uses, and the
    // two agreeing matters more than either being exact.
    final width = _advance(body, e.heightMm) * mm;
    final left = switch (e.align) {
      ShopAlign.left => e.x * mm,
      ShopAlign.centre => e.x * mm - width / 2,
      ShopAlign.right => e.x * mm - width,
    };
    // The model's y is the text's baseline; a widget is placed by its box.
    final top = (sheet.h - e.y) * mm - size * 0.82;
    out.add(
      pw.Positioned(
        left: left < 0 ? 0 : left,
        top: top < 0 ? 0 : top,
        // No box around the word: a box is a width, a width is an estimate,
        // and an estimate that comes up short breaks the word in half. The
        // word is placed by the estimate and drawn at its own width.
        child: pw.Text(
          body,
          textAlign: switch (e.align) {
            ShopAlign.left => pw.TextAlign.left,
            ShopAlign.centre => pw.TextAlign.center,
            ShopAlign.right => pw.TextAlign.right,
          },
          style: pw.TextStyle(
            font: arabic
                ? fonts.arabic
                : (e.bold ? fonts.bold : fonts.latin),
            fontSize: size,
            color: ink,
            fontFallback: [fonts.latin, fonts.arabic, fonts.bold],
          ),
        ),
      ),
    );
  }
  return out;
}
