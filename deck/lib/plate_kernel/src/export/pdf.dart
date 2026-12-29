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

/// The runes the drawing uses that Latin-1 does not carry, and what the
/// printed sheet shows instead.
///
/// One table, at the encoding boundary: the generators write the symbol the
/// drawing means (phi for a bar or a pile diameter, an en or em dash in a
/// range) and the writer prints the character this encoding can carry. The
/// alternative - writing the substitute in every generator - put two symbols
/// for one thing across the app, and the DXF and the screen kept the other one.
const Map<int, String> kPdfSubstitutes = <int, String>{
  0x03C6: '\u00f8', // phi -> the slashed o, Latin-1's diameter sign
  0x00D8: '\u00f8',
  0x2013: '-', // en dash
  0x2014: '-', // em dash
  0x2212: '-', // minus sign
  0x2264: '<=',
  0x2265: '>=',
  0x00B5: 'u', // micro sign as the unit it stands for
};

/// The text as the printed sheet carries it.
String printableText(String text) {
  final StringBuffer b = StringBuffer();
  for (final int rune in text.runes) {
    final String? sub = kPdfSubstitutes[rune];
    b.write(sub ?? String.fromCharCode(rune));
  }
  return b.toString();
}

/// True when every rune of [text] is either Latin-1 or one the table answers.
bool _printable(String text) {
  for (final int rune in text.runes) {
    if (rune > 0xFF && !kPdfSubstitutes.containsKey(rune)) return false;
  }
  return true;
}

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
    // not have. A rune Latin-1 does carry and that means the same thing in the
    // drawing is printed as itself - the diameter sign phi is a slashed o in
    // this encoding, and the two are the same symbol on paper. Anything else
    // still refuses by name: a box on a structural sheet is worse than a
    // refusal, because the reader measures off it.
    final printed = <Prim>[
      for (final Prim p in prims)
        if (p.text == null || _printable(p.text!))
          p
        else
          throw UnsupportedError(
            'The PDF writer prints Helvetica and encodes Latin-1: "${p.text}" '
            'carries a character outside it. Embed a font before printing '
            'this sheet.',
          ),
    ];
    final content = _content(printed, h);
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
    // The printed form, not the source form: the width is measured on the
    // characters that go on the paper, so a centred word stays centred after
    // the substitution.
    final text = printableText(p.text ?? '');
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
    // White paper under the word, before the word: the PDF is what gets
    // printed and sent, and a hatch line through a number is a number the
    // engineer cannot read. The box is the one [textMaskQuad] defines, so the
    // DXF masks the same area.
    final List<Pt> mask = textMaskQuad(
      p,
      widthMm: TextMetrics.widthMm(text, p.heightMm),
    );
    if (mask.isNotEmpty) {
      b.writeln('q');
      b.writeln('1 g 1 G');
      for (var i = 0; i < mask.length; i++) {
        b.writeln('${_f(mask[i].x * _ptPerMm)} ${_f(mask[i].y * _ptPerMm)} '
            '${i == 0 ? 'm' : 'l'}');
      }
      b.writeln('h f');
      b.writeln('Q');
    }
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
      } else if (r < 128 || (r >= 0xA0 && r <= 0xFF)) {
        // WinAnsi and Latin-1 agree from 0xA0 up, which is every symbol a plate
        // prints: the degree, the slashed o for a diameter, the middle dot. The
        // range used to be three hand-listed runes, so a multiplication sign
        // (0xD7) and a lower-case slashed o (0xF8) both printed as a question
        // mark - a callout that read "1 ? ?600" on the sheet and passed every
        // check, because a question mark is a printable character.
        out.writeCharCode(r);
      } else {
        // A control range Latin-1 and WinAnsi disagree on: a question mark is
        // the honest placeholder, and the writer has already refused anything
        // that is not in the encoding at all.
        out.writeCharCode(0x3F);
      }
    }
    return out.toString();
  }
}
