import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../dxf/dxf_document.dart';
import '../dxf/sheet_compose.dart' show plateTextWidthMm;
import 'arabic_shape.dart';
import 'drawing_palette.dart';
import 'report_fonts.dart';

/// A plate as a PDF page, drawn from the drawing itself.
///
/// The DXF is the source and this is the only painter: a plate is built as a
/// [DxfDocument] - the same document the file of record is written from - and
/// the page is that document's entities, in paper millimetres at the sheet's
/// own plot scale. A second painter per element would be a second drawing, and
/// two drawings of one plate disagree the first time one of them is fixed.
///
/// Nothing here is measured off the screen: the page is the sheet's paper, the
/// entities carry their own layers and colours, and the words are set in the
/// plate's two faces.
class PlatePage {
  PlatePage._();

  /// One page: the sheet's paper at the sheet's own size.
  static pw.Page page(DxfDocument doc, ReportFonts fonts) {
    final w = doc.paperWidthMm * PdfPageFormat.mm;
    final h = doc.paperHeightMm * PdfPageFormat.mm;
    final ink = _Ink(doc, w, h);

    return pw.Page(
      pageFormat: PdfPageFormat(w, h, marginAll: 0),
      build: (context) => pw.SizedBox(
        width: w,
        height: h,
        child: pw.Stack(
          children: [
            pw.Positioned(
              left: 0,
              top: 0,
              child: pw.CustomPaint(
                size: PdfPoint(w, h),
                painter: (canvas, size) => _paint(canvas, ink),
              ),
            ),
            ..._words(doc, ink, fonts),
          ],
        ),
      ),
    );
  }

  /// The plate as a PDF file, one page.
  static Future<Uint8List> pdf(DxfDocument doc) async {
    final fonts = await ReportFonts.load();
    final out = pw.Document(title: doc.title);
    out.addPage(page(doc, fonts));
    return out.save();
  }

  /// Every word, placed where its anchor says.
  ///
  /// A word in a DXF carries a point and an alignment, and a page of text
  /// carries a box: a left word starts at the point, a right word ends at it,
  /// and a centred word is placed by its own measured width. The width comes
  /// from the same face the page sets, so a centred number is centred.
  static List<pw.Widget> _words(
    DxfDocument doc,
    _Ink ink,
    ReportFonts fonts,
  ) {
    final out = <pw.Widget>[];
    // A dimension's number is a word in the dimension's own block, not an
    // entity of the drawing: a page that walks the entity list alone draws the
    // lines and the arrows and leaves the member with no measurement on it.
    final words = <DxfText>[
      for (final e in doc.entities)
        if (e is DxfText)
          e
        else if (e is DxfDimension)
          for (final part in doc.dimensionGeometry(e))
            if (part is DxfText) part,
    ];
    for (final e in words) {
      // A plate's words carry the isolate marks that keep a Latin run from
      // being reordered on the screen, and a PDF has no bidi: the marks are
      // drawn, the face has no glyph for them, and every isolated run came out
      // between two empty boxes. They are formatting, not text, and they are
      // dropped here.
      final String clean = e.text.replaceAll(
          RegExp(r'[\u200e\u200f\u202a-\u202e\u2066-\u2069]'), '');
      final arabic = _isArabic(clean);
      final size = ink.pt(e.heightMm) * 1.32;
      final text = arabic ? shapeArabic(clean) : clean;
      final width = _width(text, e.heightMm);
      var left = ink.x(e.at.x);
      switch (e.align) {
        case DxfAlign.right:
          left -= width;
        case DxfAlign.centre:
          left -= width / 2;
        case DxfAlign.left:
          break;
      }
      final top = ink.y(e.at.y) - size;
      out.add(
        pw.Positioned(
          left: left,
          top: top,
          child: pw.Transform.rotate(
            angle: e.rotationDeg * math.pi / 180,
            child: pw.Text(
              text,
              style: pw.TextStyle(
                font: arabic ? fonts.arabic : fonts.latin,
                // A plate's Arabic line carries Latin numbers and grades, and a
                // page set in one face draws boxes where the other's letters
                // are. The fallback is the other face, not a box.
                fontFallback: [arabic ? fonts.latin : fonts.arabic],
                fontSize: size,
                color: DrawingPalette.ink,
              ),
            ),
          ),
        ),
      );
    }
    return out;
  }

  /// A rough width: the faces are proportional, and a word's box only has to be
  /// close enough that a centred number sits on its line. The Latin face is
  /// narrower than the Arabic one, which is why the factor is not one.
  /// The advance of a word, from the one rule the sheet reserves room with:
  /// `plateTextWidthMm`. A renderer that measured its own way is how `Ø16@165`
  /// came to be drawn over `2734`.
  static double _width(String s, double heightMm) =>
      plateTextWidthMm(s, heightMm);

  static bool _isArabic(String s) {
    for (final r in s.runes) {
      if (r >= 0x0600 && r <= 0x06FF) return true;
    }
    return false;
  }

  /// The lines, arcs and arrows: everything that is a shape.
  static void _paint(PdfGraphics g, _Ink ink) {
    for (final e in ink.doc.entities) {
      switch (e) {
        case DxfLine(:final a, :final b):
          _stroke(g, ink, e, [(a.x, a.y), (b.x, b.y)]);
        case DxfPolyline(:final points, :final closed):
          _stroke(g, ink, e, [
            for (final p in points) (p.x, p.y),
            if (closed) (points.first.x, points.first.y),
          ]);
        case DxfCircle(:final centre, :final radiusMm):
          _circle(g, ink, e, centre, radiusMm);
        case DxfArc(:final centre, :final radiusMm, :final startDeg, :final endDeg):
          _arc(g, ink, e, centre, radiusMm, startDeg, endDeg);
        case DxfSolid(:final a, :final b, :final c, :final d):
          _solid(g, ink, e, [a, b, c, if (d != null) d]);
        case DxfDimension():
          for (final part in ink.doc.dimensionGeometry(e)) {
            if (part is DxfLine) {
              _stroke(g, ink, part, [(part.a.x, part.a.y), (part.b.x, part.b.y)]);
            } else if (part is DxfSolid) {
              _solid(g, ink, part, [
                part.a,
                part.b,
                part.c,
                if (part.d != null) part.d!,
              ]);
            }
          }
        default:
          break;
      }
    }
  }

  /// A broken line is a line the sheet says is hidden: the pile under the mat is
  /// drawn that way in the file, and a plate that prints every line solid takes
  /// that away.
  static void _dash(PdfGraphics g, DxfEntity e) {
    if (e.lineType == 'DASHED') {
      g.setLineDashPattern([3, 2]);
    } else if (e.lineType == 'CENTER') {
      // Long dash, dot, long dash: the axis pattern, so an axis is never read as
      // an edge of concrete.
      g.setLineDashPattern([6, 1.6, 1, 1.6]);
    } else {
      g.setLineDashPattern();
    }
  }

  static void _stroke(
    PdfGraphics g,
    _Ink ink,
    DxfEntity e,
    List<(double, double)> pts,
  ) {
    if (pts.length < 2) return;
    _dash(g, e);
    g
      ..setStrokeColor(ink.colourOf(e.layer))
      ..setLineWidth(ink.strokeOf(e.layer))
      ..moveTo(ink.x(pts.first.$1), ink.ys(pts.first.$2));
    for (final p in pts.skip(1)) {
      g.lineTo(ink.x(p.$1), ink.ys(p.$2));
    }
    g.strokePath();
  }

  static void _solid(
    PdfGraphics g,
    _Ink ink,
    DxfEntity e,
    List<DxfPoint> pts,
  ) {
    if (pts.isEmpty) return;
    g
      ..setFillColor(ink.colourOf(e.layer))
      ..moveTo(ink.x(pts.first.x), ink.ys(pts.first.y));
    for (final p in pts.skip(1)) {
      g.lineTo(ink.x(p.x), ink.ys(p.y));
    }
    g
      ..closePath()
      ..fillPath();
  }

  static void _circle(
    PdfGraphics g,
    _Ink ink,
    DxfEntity e,
    DxfPoint centre,
    double r,
  ) {
    final cx = ink.x(centre.x), cy = ink.ys(centre.y), rr = ink.pt(r);
    g
      ..setStrokeColor(ink.colourOf(e.layer))
      ..setLineWidth(ink.strokeOf(e.layer))
      ..drawEllipse(cx, cy, rr, rr)
      ..strokePath();
  }

  static void _arc(
    PdfGraphics g,
    _Ink ink,
    DxfEntity e,
    DxfPoint centre,
    double r,
    double startDeg,
    double endDeg,
  ) {
    // A curve on paper is a run of short lines: the file carries the true arc,
    // and the page carries what the eye reads.
    const steps = 48;
    final span = endDeg - startDeg;
    g
      ..setStrokeColor(ink.colourOf(e.layer))
      ..setLineWidth(ink.strokeOf(e.layer));
    for (var i = 0; i <= steps; i++) {
      final a = (startDeg + span * i / steps) * math.pi / 180;
      final x = ink.x(centre.x + r * math.cos(a));
      final y = ink.ys(centre.y + r * math.sin(a));
      if (i == 0) {
        g.moveTo(x, y);
      } else {
        g.lineTo(x, y);
      }
    }
    g.strokePath();
  }
}

/// The mapping from the drawing's units to the page, and the colour a layer
/// prints in.
class _Ink {
  _Ink(this.doc, this.pageWidthPt, this.pageHeightPt);

  final DxfDocument doc;
  final double pageWidthPt;
  final double pageHeightPt;

  /// One drawing unit in points on the paper.
  double get _ptPerUnit => PdfPageFormat.mm / (doc.plotScale <= 0 ? 1 : doc.plotScale);

  double x(double units) => units * _ptPerUnit;

  /// A word is placed in the page's own box, which is measured down from the
  /// head; the drawing is measured up from the sheet's foot.
  double y(double units) => pageHeightPt - units * _ptPerUnit;

  /// A shape, in the canvas's own axes: the canvas measures up from the sheet's
  /// foot, the same way the drawing does.
  double ys(double units) => units * _ptPerUnit;

  double pt(double units) => units * _ptPerUnit;

  PdfColor colourOf(String layer) {
    for (final l in doc.layers) {
      if (l.name != layer) continue;
      return switch (l.color) {
        1 => DrawingPalette.mainSteel,
        3 => DrawingPalette.mesh,
        4 => DrawingPalette.links,
        6 => DrawingPalette.stop,
        8 => const PdfColor.fromInt(0xFF6B6B6B),
        _ => DrawingPalette.ink,
      };
    }
    return DrawingPalette.ink;
  }

  /// The pen a layer prints at.
  ///
  /// The drawing's own pen weights are set for a file that is plotted at the
  /// sheet's scale, and at that size the concrete edge and the pile came out
  /// lighter than the steel inside them: the plan read as a background layer.
  /// The paper sets the pens it prints at - the outline and the pile at the
  /// steel's weight, the steel at its own, the mesh under both - and the file
  /// keeps its own.
  double strokeOf(String layer) => switch (layer) {
        'outline' || 'mainSteel' || 'title' => DrawingPalette.strokeMain,
        'mesh' => DrawingPalette.strokeMesh,
        _ => DrawingPalette.strokeOutline,
      };
}
