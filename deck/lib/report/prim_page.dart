/// A plate as a PDF page, drawn from the primitives the plate kernel emits.
///
/// The plates the app shows and exports are drawn by the kernel as [Prim]s: a
/// line, a fill, a circle, an arc and a word, on the paper in millimetres. The
/// report set needs the same drawing as a page inside its own document, and the
/// two ways to get one are to re-draw it - a second drawing of one plate, which
/// disagrees with the first the day either is fixed - or to put the primitives
/// on a page. This is the second: one painter for the geometry, one placed word
/// per text primitive, the same faces the rest of the report prints.
library;

import 'dart:math' as math;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:vector_math/vector_math_64.dart' show Matrix4;

import '../plate_kernel/src/emit.dart';
import '../plate_kernel/src/entity.dart' show HAlign, VAlign;
import '../plate_kernel/src/geom.dart';
import '../plate_kernel/src/paper.dart';
import 'arabic_shape.dart';
import 'drawing_palette.dart';

const double _mm = PdfPageFormat.mm;

/// One composed sheet as a page, at its own paper size.
///
/// The whole sheet is one painter: the geometry and the words are the same
/// primitives on the same paper, and a word placed by a widget box sits a
/// fraction of a millimetre off the baseline the plate's own PDF puts it on.
pw.Page primPage({
  required List<Prim> prims,
  required Paper paper,
  required pw.Font latin,
  required pw.Font arabic,
  PdfColor ink = DrawingPalette.ink,
}) {
  final double w = paper.widthMm * _mm;
  final double h = paper.heightMm * _mm;
  return pw.Page(
    pageFormat: PdfPageFormat(w, h, marginAll: 0),
    build: (pw.Context context) => pw.CustomPaint(
      size: PdfPoint(w, h),
      painter: (PdfGraphics g, PdfPoint size) =>
          _draw(g, context, prims, latin, arabic, ink),
    ),
  );
}

void _draw(
  PdfGraphics g,
  pw.Context context,
  List<Prim> prims,
  pw.Font latin,
  pw.Font arabic,
  PdfColor ink,
) {
  _paint(g, prims, ink);
  for (final Prim p in prims) {
    if (p.kind != PrimKind.text) continue;
    _word(g, context, p, latin, arabic, ink);
  }
}

/// One word, on the baseline the primitive names.
///
/// The plate's own PDF puts a word's baseline at `at.y` moved by its alignment
/// and its vertical alignment; the page does the same, so a caption sits the
/// same distance under its rule in both files. The width comes from the face
/// that draws it, so a centred word is centred in Manrope and not in a table of
/// Helvetica advances.
void _word(
  PdfGraphics g,
  pw.Context context,
  Prim p,
  pw.Font latin,
  pw.Font arabic,
  PdfColor ink,
) {
  final String raw = p.text ?? '';
  if (raw.isEmpty || p.heightMm <= 0) return;
  final String clean = raw.replaceAll(
    RegExp(r'[\u200e\u200f\u202a-\u202e\u2066-\u2069]'),
    '',
  );
  final bool rtl = _isArabic(clean);
  // The page is a left-to-right writer: an Arabic word is shaped and put in
  // visual order here, the way the plate's own PDF does it.
  final String text = rtl ? shapeArabic(clean) : clean;
  final double size = p.heightMm * _mm * 1.32;
  final pw.Font primary = rtl ? arabic : latin;
  final pw.Font fallback = rtl ? latin : arabic;
  final PdfFont primaryFace = primary.getFont(context);
  final PdfFont fallbackFace = fallback.getFont(context);

  // The runs of one face: a Latin number inside an Arabic word, or the
  // diameter sign beside a bar mark, is drawn from the other face instead of
  // as the box the primary face has no glyph for.
  final List<(String, PdfFont)> runs = <(String, PdfFont)>[];
  final StringBuffer buf = StringBuffer();
  PdfFont? runFace;
  for (final int c in text.runes) {
    final PdfFont face = primaryFace.isRuneSupported(c) || !fallbackFace.isRuneSupported(c)
        ? primaryFace
        : fallbackFace;
    if (runFace != null && face != runFace) {
      runs.add((buf.toString(), runFace));
      buf.clear();
    }
    runFace = face;
    buf.writeCharCode(c);
  }
  if (buf.isNotEmpty && runFace != null) runs.add((buf.toString(), runFace));

  double width = 0;
  for (final (String s, PdfFont face) in runs) {
    width += (face.stringMetrics(s) * size).advanceWidth;
  }
  var dx = 0.0;
  switch (p.align) {
    case HAlign.right:
      dx = -width;
    case HAlign.center:
      dx = -width / 2;
    case HAlign.left:
      dx = 0;
  }
  double dy = 0;
  switch (p.valign) {
    case VAlign.baseline:
      dy = 0;
    case VAlign.bottom:
      dy = TextMetrics.descentFactor * size;
    case VAlign.middle:
      dy = -(TextMetrics.capHeightFactor * size / 2);
    case VAlign.top:
      dy = -(TextMetrics.capHeightFactor * size);
  }
  final double bx = p.at!.x * _mm;
  final double by = p.at!.y * _mm;

  g.setColor(ink);
  // The word is drawn in its own frame: the anchor is the point, the rotation
  // turns the frame about it, and the alignment moves the word along the
  // frame's own axes. Applied to the page instead, a centred vertical
  // dimension was pushed sideways by half its length and printed across the
  // dimension line it labels.
  final double rad = p.rotationDeg * math.pi / 180;
  g.saveContext();
  g.setTransform(
    Matrix4.identity()
      ..translate(bx, by)
      ..rotateZ(rad),
  );
  var x = dx;
  final double y = dy;
  for (final (String s, PdfFont face) in runs) {
    g.drawString(face, size, s, x, y);
    x += (face.stringMetrics(s) * size).advanceWidth;
  }
  g.restoreContext();
}

/// Every line, fill, circle and arc on the sheet.
///
/// The paper's origin is the bottom left corner in both coordinate systems, so
/// a primitive's own millimetres are the page's, with no flip and no scale.
void _paint(PdfGraphics g, List<Prim> prims, PdfColor ink) {
  for (final Prim p in prims) {
    switch (p.kind) {
      case PrimKind.line:
      case PrimKind.fill:
        if (p.pts.length < 2) continue;
        _pen(g, p, ink);
        for (int i = 0; i < p.pts.length; i++) {
          final Pt q = p.pts[i];
          if (i == 0) {
            g.moveTo(q.x * _mm, q.y * _mm);
          } else {
            g.lineTo(q.x * _mm, q.y * _mm);
          }
        }
        if (p.kind == PrimKind.fill) {
          g.fillPath();
        } else {
          g.strokePath();
        }
      case PrimKind.circle:
        final Pt c = p.center!;
        _pen(g, p, ink);
        g.drawEllipse(
          c.x * _mm,
          c.y * _mm,
          p.radiusMm * 2 * _mm,
          p.radiusMm * 2 * _mm,
        );
      case PrimKind.arc:
        final Pt c = p.center!;
        final double r = p.radiusMm;
        _pen(g, p, ink);
        final int steps = math.max(4, (p.sweepDeg.abs() / 5).ceil());
        for (int i = 0; i <= steps; i++) {
          final double a = degToRad(p.startDeg + p.sweepDeg * i / steps);
          final double x = (c.x + r * math.cos(a)) * _mm;
          final double y = (c.y + r * math.sin(a)) * _mm;
          if (i == 0) {
            g.moveTo(x, y);
          } else {
            g.lineTo(x, y);
          }
        }
        g.strokePath();
      case PrimKind.text:
        break;
    }
  }
}

void _pen(PdfGraphics g, Prim p, PdfColor ink) {
  g
    ..setColor(ink)
    ..setLineWidth(math.max(0.05, p.weightMm) * _mm)
    ..setLineCap(PdfLineCap.round)
    ..setLineJoin(PdfLineJoin.round);
  final List<double> dash = p.lineType.dashPatternMm;
  g.setLineDashPattern(<num>[
    if (dash.isNotEmpty) ...<double>[for (final double d in dash) d * _mm],
  ]);
}

bool _isArabic(String s) {
  for (final int r in s.runes) {
    if (r >= 0x0600 && r <= 0x06FF) return true;
  }
  return false;
}
