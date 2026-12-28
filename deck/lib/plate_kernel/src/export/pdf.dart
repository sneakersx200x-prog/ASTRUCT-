/// A vector PDF: one page per sheet, no images, real text.
///
/// Written directly rather than through a widget tree, so what the file says
/// about itself is what the drawing is: the MediaBox is the paper in points, the
/// content stream is lines and fills, and every word is a text-showing operator
/// in a standard face, not a path and not a picture.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../../report/identity.dart' show kAppName;
import '../emit.dart';
import '../entity.dart';
import '../geom.dart';
import '../paper.dart';

const double _ptPerMm = 72 / 25.4;

class PdfWriter {
  const PdfWriter();

  /// A one-page PDF of [prims] on [paper].
  Uint8List write(
    List<Prim> prims,
    Paper paper, {
    String title = 'Plate',
    String author = kAppName,
  }) {
    final w = paper.widthMm * _ptPerMm;
    final h = paper.heightMm * _ptPerMm;
    // The writer prints the standard-14 face and encodes Latin-1: a character
    // outside it would go out as a blank box, which is a word the reader does
    // not have. It refuses by name instead, and the caller says why.
    for (final p in prims) {
      final String? text = p.text;
      if (text == null) continue;
      for (final int rune in text.runes) {
        if (rune > 0xFF) {
          throw UnsupportedError(
            'The PDF writer prints Helvetica and encodes Latin-1: "$text" '
            'carries a character outside it. Embed a font before printing '
            'this sheet.',
          );
        }
      }
    }
    final content = _content(prims, h);
    final bytes = content.codeUnits.isEmpty
        ? <int>[]
        : latin1.encode(content);

    final objects = <String>[
      '<< /Type /Catalog /Pages 2 0 R >>',
      '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${_f(w)} ${_f(h)}] '
          '/Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',
      '<< /Length ${bytes.length} >>\nstream\n$content\nendstream',
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/Encoding /WinAnsiEncoding >>',
      '<< /Title (${_pdfString(title)}) /Producer (${_pdfString(author)}) >>',
    ];

    final out = BytesBuilder();
    void w2(String s) => out.add(latin1.encode(s));
    w2('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');
    final offsets = <int>[];
    var pos = out.length;
    for (var i = 0; i < objects.length; i++) {
      offsets.add(pos);
      final chunk = '${i + 1} 0 obj\n${objects[i]}\nendobj\n';
      w2(chunk);
      pos += latin1.encode(chunk).length;
    }
    final xref = out.length;
    w2('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
    for (final o in offsets) {
      w2('${o.toString().padLeft(10, '0')} 00000 n \n');
    }
    w2('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R /Info 6 0 R >>\n'
        'startxref\n$xref\n%%EOF\n');
    return out.toBytes();
  }

  /// The prims that produce no ink in the content stream.
  ///
  /// A prim the writer skips - a word with no text, a text with no height - is a
  /// line the preview shows and the paper does not. The check that the file is
  /// the preview starts here: the stream is written by the same writers [write]
  /// uses, one prim at a time, so a prim that leaves no operator behind is
  /// named by its place in the list rather than argued about.
  List<int> silentPrims(List<Prim> prims, Paper paper) {
    final double h = paper.heightMm * _ptPerMm;
    final List<int> out = <int>[];
    for (var i = 0; i < prims.length; i++) {
      if (_content(<Prim>[prims[i]], h).trim().isEmpty) out.add(i);
    }
    return out;
  }

  String _content(List<Prim> prims, double pageH) {
    final b = StringBuffer();
    for (final p in prims) {
      switch (p.kind) {
        case PrimKind.line:
          _poly(b, p, pageH, close: false, fill: false);
        case PrimKind.fill:
          _poly(b, p, pageH, close: true, fill: true);
        case PrimKind.circle:
          _circle(b, p, pageH);
        case PrimKind.arc:
          _arc(b, p, pageH);
        case PrimKind.text:
          _text(b, p, pageH);
      }
    }
    return b.toString();
  }

  void _setPen(StringBuffer b, Prim p) {
    b.writeln('q');
    b.writeln('${_f(p.weightMm * _ptPerMm)} w');
    b.writeln('1 J 1 j');
    final dash = p.lineType.dashPatternMm;
    if (dash.isEmpty) {
      b.writeln('[] 0 d');
    } else {
      b.writeln('[${dash.map((d) => _f(d * _ptPerMm)).join(' ')}] 0 d');
    }
    b.writeln('0 g 0 G');
  }

  void _poly(StringBuffer b, Prim p, double pageH, {
    required bool close,
    required bool fill,
  }) {
    if (p.pts.length < 2) return;
    _setPen(b, p);
    for (var i = 0; i < p.pts.length; i++) {
      final q = p.pts[i];
      b.writeln('${_f(q.x * _ptPerMm)} ${_f(q.y * _ptPerMm)} '
          '${i == 0 ? 'm' : 'l'}');
    }
    if (close) b.writeln('h');
    b.writeln(fill ? 'f' : 'S');
    b.writeln('Q');
  }

  void _circle(StringBuffer b, Prim p, double pageH) {
    final c = p.center!;
    final r = p.radiusMm;
    _setPen(b, p);
    final cx = c.x * _ptPerMm;
    final cy = c.y * _ptPerMm;
    final rr = r * _ptPerMm;
    const k = 0.5522847498;
    b.writeln('${_f(cx + rr)} ${_f(cy)} m');
    b.writeln('${_f(cx + rr)} ${_f(cy + rr * k)} ${_f(cx + rr * k)} ${_f(cy + rr)} ${_f(cx)} ${_f(cy + rr)} c');
    b.writeln('${_f(cx - rr * k)} ${_f(cy + rr)} ${_f(cx - rr)} ${_f(cy + rr * k)} ${_f(cx - rr)} ${_f(cy)} c');
    b.writeln('${_f(cx - rr)} ${_f(cy - rr * k)} ${_f(cx - rr * k)} ${_f(cy - rr)} ${_f(cx)} ${_f(cy - rr)} c');
    b.writeln('${_f(cx + rr * k)} ${_f(cy - rr)} ${_f(cx + rr)} ${_f(cy - rr * k)} ${_f(cx + rr)} ${_f(cy)} c');
    b.writeln('S');
    b.writeln('Q');
  }

  void _arc(StringBuffer b, Prim p, double pageH) {
    final c = p.center!;
    final r = p.radiusMm;
    _setPen(b, p);
    final steps = math.max(4, (p.sweepDeg.abs() / 5).ceil());
    for (var i = 0; i <= steps; i++) {
      final a = degToRad(p.startDeg + p.sweepDeg * i / steps);
      final x = (c.x + r * math.cos(a)) * _ptPerMm;
      final y = (c.y + r * math.sin(a)) * _ptPerMm;
      b.writeln('${_f(x)} ${_f(y)} ${i == 0 ? 'm' : 'l'}');
    }
    b.writeln('S');
    b.writeln('Q');
  }

  void _text(StringBuffer b, Prim p, double pageH) {
    final size = p.heightMm * _ptPerMm;
    if (size <= 0) return;
    final text = p.text ?? '';
    if (text.isEmpty) return;
    final width = TextMetrics.widthMm(text, p.heightMm) * _ptPerMm;
    var dx = 0.0;
    switch (p.align) {
      case HAlign.left:
        dx = 0;
      case HAlign.center:
        dx = -width / 2;
      case HAlign.right:
        dx = -width;
    }
    var dy = 0.0;
    switch (p.valign) {
      case VAlign.baseline:
        dy = 0;
      case VAlign.bottom:
        dy = TextMetrics.descentFactor * size;
      case VAlign.middle:
        dy = -(TextMetrics.capHeightFactor * size / 2);
      case VAlign.top:
        dy = -TextMetrics.capHeightFactor * size;
    }
    final a = degToRad(p.rotationDeg);
    final cos = math.cos(a), sin = math.sin(a);
    final ax = p.at!.x * _ptPerMm;
    final ay = p.at!.y * _ptPerMm;
    // The anchor is rotated about the insertion point: a rotated word keeps its
    // point and turns about it.
    final ox = ax + dx * cos - dy * sin;
    final oy = ay + dx * sin + dy * cos;
    b.writeln('BT');
    b.writeln('/F1 ${_f(size)} Tf');
    b.writeln('${_f(cos)} ${_f(sin)} ${_f(-sin)} ${_f(cos)} ${_f(ox)} ${_f(oy)} Tm');
    b.writeln('(${_pdfString(text)}) Tj');
    b.writeln('ET');
  }

  String _f(double v) => v.toStringAsFixed(3);

  String _pdfString(String s) {
    final out = StringBuffer();
    for (final r in s.runes) {
      if (r == 0x28 || r == 0x29 || r == 0x5C) {
        out.write('\\');
        out.writeCharCode(r);
      } else if (r < 128) {
        out.writeCharCode(r);
      } else {
        // WinAnsi covers the few symbols a plate uses: degree, Oslash, dot.
        final b = switch (r) {
          0xB0 => 0xB0,
          0xD8 => 0xD8,
          0xB7 => 0xB7,
          _ => 0x3F,
        };
        out.writeCharCode(b);
      }
    }
    return out.toString();
  }
}
