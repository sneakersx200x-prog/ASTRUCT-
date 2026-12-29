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

import '../../../report/arabic_shape.dart' show shapeArabic;
import '../../../report/identity.dart' show kAppName;
import '../emit.dart';
import '../entity.dart';
import '../geom.dart';
import '../paper.dart';
import 'pdf_font.dart';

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
  ///
  /// [fontTtf] is a TrueType face embedded in the file, and it is the face the
  /// words Latin-1 cannot carry are printed in. Without it such a word refuses
  /// by name: a sheet whose own project name cannot print is a sheet that says
  /// so, not one that prints a box where the name was.
  Uint8List write(
    List<Prim> prims,
    Paper paper, {
    String title = 'Plate',
    String author = kAppName,
    Uint8List? fontTtf,
    String fontName = 'PlateFace',
  }) {
    final w = paper.widthMm * _ptPerMm;
    final h = paper.heightMm * _ptPerMm;
    final PdfFont? face =
        fontTtf == null ? null : PdfFont.parse(fontTtf, name: fontName);

    // Which words need the embedded face is a question about the text, not
    // about the sheet: an English callout stays in the standard face and an
    // Arabic name goes in the embedded one, on the same page.
    var usesFace = false;
    for (final Prim p in prims) {
      final String? t = p.text;
      if (t == null || _printable(t)) continue;
      if (face == null) {
        throw UnsupportedError(
          'The PDF writer prints Helvetica and encodes Latin-1: "$t" carries a '
          'character outside it and no face was handed to the writer. Embed a '
          'font before printing this sheet.',
        );
      }
      usesFace = true;
    }

    final used = <int>{};
    final content = _content(prims, h, usesFace ? face : null, used);
    final bytes = content.codeUnits.isEmpty
        ? <int>[]
        : latin1.encode(content);

    final objects = <List<int>>[
      _ascii('<< /Type /Catalog /Pages 2 0 R >>'),
      _ascii('<< /Type /Pages /Kids [3 0 R] /Count 1 >>'),
      _ascii('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${_f(w)} ${_f(h)}] '
          '/Resources << /Font << /F1 5 0 R'
          '${usesFace ? ' /F2 10 0 R' : ''} >> >> /Contents 4 0 R >>'),
      <int>[
        ..._ascii('<< /Length ${bytes.length} >>\nstream\n'),
        ...bytes,
        ..._ascii('\nendstream'),
      ],
      _ascii('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/Encoding /WinAnsiEncoding >>'),
      _ascii('<< /Title ${_pdfText(title)} /Producer ${_pdfText(author)} >>'),
    ];
    if (usesFace) objects.addAll(_faceObjects(face!, used));

    final out = BytesBuilder();
    out.add(_ascii('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n'));
    final offsets = <int>[];
    for (var i = 0; i < objects.length; i++) {
      offsets.add(out.length);
      out.add(_ascii('${i + 1} 0 obj\n'));
      out.add(objects[i]);
      out.add(_ascii('\nendobj\n'));
    }
    final xref = out.length;
    out.add(_ascii('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n'));
    for (final o in offsets) {
      out.add(_ascii('${o.toString().padLeft(10, '0')} 00000 n \n'));
    }
    out.add(_ascii(
        'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R /Info 6 0 R >>\n'
        'startxref\n$xref\n%%EOF\n'));
    return out.toBytes();
  }

  List<int> _ascii(String s) => latin1.encode(s);

  /// The five objects an embedded face adds: the font program, its descriptor,
  /// the CIDFontType2 descendant, the Type0 font the page names, and the
  /// ToUnicode map that keeps the words extractable and copyable.
  ///
  /// The widths are the face's own, for the glyphs this page actually sets.
  List<List<int>> _faceObjects(PdfFont face, Set<int> used) {
    final name = face.name.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    final bbox = face.bbox.map(face.perMille).join(' ');
    final sorted = used.toList()..sort();
    final widths = StringBuffer();
    for (final g in sorted) {
      final adv = g < face.advances.length ? face.advances[g] : 0;
      widths.write('$g [${face.perMille(adv)}] ');
    }
    final dw = face.perMille(face.advances.isEmpty ? 0 : face.advances[0]);
    final back = <int, int>{};
    face.cmap.forEach((rune, gid) => back.putIfAbsent(gid, () => rune));
    final map = StringBuffer()
      ..writeln('/CIDInit /ProcSet findresource begin')
      ..writeln('12 dict begin')
      ..writeln('begincmap')
      ..writeln('/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) '
          '/Supplement 0 >> def')
      ..writeln('/CMapName /Adobe-Identity-UCS def')
      ..writeln('/CMapType 2 def')
      ..writeln('1 begincodespacerange')
      ..writeln('<0000> <FFFF>')
      ..writeln('endcodespacerange');
    final entries = <String>[
      for (final g in sorted)
        '<${g.toRadixString(16).padLeft(4, '0')}> '
            '<${_utf16Hex(back[g] ?? 0x20)}>',
    ];
    for (var i = 0; i < entries.length; i += 100) {
      final chunk = entries.sublist(i, math.min(i + 100, entries.length));
      map.writeln('${chunk.length} beginbfchar');
      for (final e in chunk) {
        map.writeln(e);
      }
      map.writeln('endbfchar');
    }
    map
      ..writeln('endcmap')
      ..writeln('CMapName currentdict /CMap defineresource pop')
      ..writeln('end')
      ..writeln('end');
    final mapBytes = latin1.encode(map.toString());
    return <List<int>>[
      <int>[
        ..._ascii('<< /Length ${face.bytes.length} '
            '/Length1 ${face.bytes.length} >>\nstream\n'),
        ...face.bytes,
        ..._ascii('\nendstream'),
      ],
      _ascii('<< /Type /FontDescriptor /FontName /$name /Flags 4 '
          '/FontBBox [$bbox] /ItalicAngle 0 '
          '/Ascent ${face.perMille(face.ascent)} '
          '/Descent ${face.perMille(face.descent)} '
          '/CapHeight ${face.perMille(face.capHeight)} /StemV 80 '
          '/FontFile2 7 0 R >>'),
      _ascii('<< /Type /Font /Subtype /CIDFontType2 /BaseFont /$name '
          '/CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) '
          '/Supplement 0 >> /FontDescriptor 8 0 R /DW $dw '
          '/W [$widths] /CIDToGIDMap /Identity >>'),
      _ascii('<< /Type /Font /Subtype /Type0 /BaseFont /$name '
          '/Encoding /Identity-H /DescendantFonts [9 0 R] '
          '/ToUnicode 11 0 R >>'),
      <int>[
        ..._ascii('<< /Length ${mapBytes.length} >>\nstream\n'),
        ...mapBytes,
        ..._ascii('\nendstream'),
      ],
    ];
  }

  /// One character as UTF-16BE hex digits, which is what a ToUnicode map and a
  /// text string carry: a surrogate pair where the character is outside the
  /// BMP, and a plain four-digit word where it is not.
  String _utf16Hex(int rune) {
    if (rune <= 0xFFFF) return rune.toRadixString(16).padLeft(4, '0');
    final v = rune - 0x10000;
    final hi = 0xD800 + (v >> 10);
    final lo = 0xDC00 + (v & 0x3FF);
    return '${hi.toRadixString(16).padLeft(4, '0')}'
        '${lo.toRadixString(16).padLeft(4, '0')}';
  }

  String _content(
    List<Prim> prims,
    double pageH,
    PdfFont? face,
    Set<int> used,
  ) {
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
          _text(b, p, pageH, face, used);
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

  void _text(
    StringBuffer b,
    Prim p,
    double pageH,
    PdfFont? face,
    Set<int> used,
  ) {
    final size = p.heightMm * _ptPerMm;
    if (size <= 0) return;
    final raw = p.text ?? '';
    if (raw.isEmpty) return;
    // A word Latin-1 cannot carry is printed in the embedded face. It is shaped
    // first: the page draws a glyph at a time, left to right, and Arabic set
    // that way comes out unjoined and in the order it was stored. The shaping
    // is the module the drawing pages already use, so both writers print the
    // same word the same way.
    final withFace = face != null && !_printable(raw);
    // The printed form, not the source form: the width is measured on the
    // characters that go on the paper, so a centred word stays centred after
    // the substitution.
    final text = withFace ? shapeArabic(raw) : printableText(raw);
    if (text.isEmpty) return;
    final width = withFace
        ? _faceWidth(text, face, size)
        : TextMetrics.widthMm(text, p.heightMm) * _ptPerMm;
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
    b.writeln('${withFace ? '/F2' : '/F1'} ${_f(size)} Tf');
    b.writeln('${_f(cos)} ${_f(sin)} ${_f(-sin)} ${_f(cos)} ${_f(ox)} ${_f(oy)} Tm');
    if (withFace) {
      // Identity-H addresses glyphs, not characters: the string is the glyph
      // ids in two-byte hex, and the ToUnicode map beside the font is what
      // makes the word extractable again.
      final hex = StringBuffer('<');
      for (final int r in text.runes) {
        final g = face.glyphOf(r);
        used.add(g);
        hex.write(g.toRadixString(16).padLeft(4, '0'));
      }
      hex.write('>');
      b.writeln('$hex Tj');
    } else {
      b.writeln('(${_pdfString(text)}) Tj');
    }
    b.writeln('ET');
  }

  /// A word's width in the embedded face, from the face's own advances: the
  /// standard face's width table would put an Arabic word somewhere its letters
  /// do not reach.
  double _faceWidth(String text, PdfFont face, double sizePt) {
    var mm = 0.0;
    for (final int r in text.runes) {
      mm += face.advancePt(face.glyphOf(r), sizePt);
    }
    return mm;
  }

  /// A document string: `(...)` where Latin-1 carries it, and a UTF-16BE hex
  /// string where it does not. The title of a plate is the project's own name,
  /// so a document whose page can print it must carry it in its own properties
  /// too.
  String _pdfText(String s) {
    var latin = true;
    for (final int r in s.runes) {
      if (r > 0xFF) {
        latin = false;
        break;
      }
    }
    if (latin) return '(${_pdfString(s)})';
    final hex = StringBuffer('<FEFF');
    for (final int r in s.runes) {
      hex.write(_utf16Hex(r));
    }
    hex.write('>');
    return hex.toString();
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
