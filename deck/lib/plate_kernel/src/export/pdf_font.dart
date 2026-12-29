/// A TrueType face, read far enough to print with it.
///
/// The PDF writer used to print the standard-14 face and encode Latin-1, which
/// meant an Arabic project name could not go on a sheet at all. It embeds this
/// face instead: the file goes into the PDF as a CIDFontType2 descendant, the
/// characters are addressed by glyph id in Identity-H, and the widths come from
/// the face's own `hmtx`, so a centred word is centred in the face that prints
/// it.
///
/// Read here, not in the writer, because this is the part that knows the
/// sfnt layout: table directory, `cmap` formats 4 and 12, `hmtx` advances.
library;

import 'dart:typed_data';

class PdfFont {
  PdfFont._({
    required this.bytes,
    required this.name,
    required this.unitsPerEm,
    required this.advances,
    required this.cmap,
    required this.ascent,
    required this.descent,
    required this.capHeight,
    required this.bbox,
  });

  /// The font program, embedded whole. The writer does not subset: a sheet
  /// carries a handful of words and the file is the one the app already ships,
  /// so the subsetting would be a second parser between the face and the page.
  final Uint8List bytes;

  /// The PostScript name the PDF calls the face.
  final String name;

  final int unitsPerEm;

  /// Advance width per glyph, in font units.
  final List<int> advances;

  /// Character code -> glyph id, from the face's Unicode `cmap`.
  final Map<int, int> cmap;

  final int ascent;
  final int descent;
  final int capHeight;

  /// `[xMin, yMin, xMax, yMax]` in font units.
  final List<int> bbox;

  /// Every rune the face can draw, as glyph ids. Runes it has no glyph for fall
  /// back to the notdef box, which is what the face itself would draw.
  int glyphOf(int rune) => cmap[rune] ?? 0;

  /// The width of one glyph at [sizePt], in points.
  double advancePt(int glyph, double sizePt) =>
      (glyph < advances.length ? advances[glyph] : 0) * sizePt / unitsPerEm;

  /// A font-unit measurement in the 1000-unit em a PDF font dictionary wants.
  int perMille(int v) => (v * 1000 / unitsPerEm).round();

  static PdfFont parse(Uint8List bytes, {String name = 'PlateFace'}) {
    final d = ByteData.sublistView(bytes);
    if (d.lengthInBytes < 12) {
      throw const FormatException('The font file is too short to be a face');
    }
    final numTables = d.getUint16(4);
    final tables = <String, int>{};
    for (var i = 0; i < numTables; i++) {
      final rec = 12 + i * 16;
      if (rec + 16 > d.lengthInBytes) break;
      final tag = String.fromCharCodes(<int>[
        d.getUint8(rec),
        d.getUint8(rec + 1),
        d.getUint8(rec + 2),
        d.getUint8(rec + 3),
      ]);
      tables[tag] = d.getUint32(rec + 8);
    }
    final head = tables['head'];
    final maxp = tables['maxp'];
    final hhea = tables['hhea'];
    final hmtx = tables['hmtx'];
    final cmapOff = tables['cmap'];
    if (head == null ||
        maxp == null ||
        hhea == null ||
        hmtx == null ||
        cmapOff == null) {
      throw const FormatException('The font file is missing a table a PDF '
          'needs (head, maxp, hhea, hmtx, cmap)');
    }

    final unitsPerEm = d.getUint16(head + 18);
    final bbox = <int>[
      d.getInt16(head + 36),
      d.getInt16(head + 38),
      d.getInt16(head + 40),
      d.getInt16(head + 42),
    ];
    final numGlyphs = d.getUint16(maxp + 4);
    final ascent = d.getInt16(hhea + 4);
    final descent = d.getInt16(hhea + 6);
    final nHmetrics = d.getUint16(hhea + 34);

    final advances = List<int>.filled(numGlyphs, 0);
    var last = 0;
    for (var g = 0; g < numGlyphs; g++) {
      if (g < nHmetrics) {
        last = d.getUint16(hmtx + g * 4);
      }
      // Past numberOfHMetrics every glyph repeats the last advance; that is
      // what the table means, not a gap.
      advances[g] = last;
    }

    var capHeight = (ascent * 0.72).round();
    final os2 = tables['OS/2'];
    if (os2 != null && d.getUint16(os2) >= 2 && os2 + 90 <= d.lengthInBytes) {
      final ch = d.getInt16(os2 + 88);
      if (ch > 0) capHeight = ch;
    }

    final cmap = _cmap(d, cmapOff);
    if (cmap.isEmpty) {
      throw const FormatException('The font file has no Unicode cmap');
    }
    return PdfFont._(
      bytes: bytes,
      name: name,
      unitsPerEm: unitsPerEm == 0 ? 1000 : unitsPerEm,
      advances: advances,
      cmap: cmap,
      ascent: ascent,
      descent: descent,
      capHeight: capHeight,
      bbox: bbox,
    );
  }

  /// The Unicode map. Format 12 is read when the face has one (it carries the
  /// characters outside the BMP), format 4 otherwise; both are the two a
  /// Unicode face actually ships.
  static Map<int, int> _cmap(ByteData d, int base) {
    final n = d.getUint16(base + 2);
    int? best;
    var bestScore = -1;
    for (var i = 0; i < n; i++) {
      final rec = base + 4 + i * 8;
      final platform = d.getUint16(rec);
      final encoding = d.getUint16(rec + 2);
      final off = base + d.getUint32(rec + 4);
      final format = d.getUint16(off);
      var score = 0;
      if (format == 12) score = 30;
      if (format == 4) score = 20;
      if (score == 0) continue;
      if (platform == 3 && encoding == 10) score += 5;
      if (platform == 3 && encoding == 1) score += 4;
      if (platform == 0) score += 3;
      if (score > bestScore) {
        bestScore = score;
        best = off;
      }
    }
    if (best == null) return <int, int>{};
    final format = d.getUint16(best);
    if (format == 12) return _format12(d, best);
    if (format == 4) return _format4(d, best);
    return <int, int>{};
  }

  static Map<int, int> _format4(ByteData d, int off) {
    final segX2 = d.getUint16(off + 6);
    final seg = segX2 ~/ 2;
    final endAt = off + 14;
    final startAt = endAt + segX2 + 2;
    final deltaAt = startAt + segX2;
    final rangeAt = deltaAt + segX2;
    final out = <int, int>{};
    for (var i = 0; i < seg; i++) {
      final end = d.getUint16(endAt + i * 2);
      final start = d.getUint16(startAt + i * 2);
      final delta = d.getInt16(deltaAt + i * 2);
      final rangeOff = d.getUint16(rangeAt + i * 2);
      if (start > end) continue;
      for (var c = start; c <= end && c != 0xFFFF; c++) {
        int glyph;
        if (rangeOff == 0) {
          glyph = (c + delta) & 0xFFFF;
        } else {
          final at = rangeAt + i * 2 + rangeOff + (c - start) * 2;
          if (at + 2 > d.lengthInBytes) continue;
          glyph = d.getUint16(at);
          if (glyph != 0) glyph = (glyph + delta) & 0xFFFF;
        }
        if (glyph != 0) out[c] = glyph;
      }
    }
    return out;
  }

  static Map<int, int> _format12(ByteData d, int off) {
    final nGroups = d.getUint32(off + 12);
    final out = <int, int>{};
    for (var g = 0; g < nGroups; g++) {
      final at = off + 16 + g * 12;
      if (at + 12 > d.lengthInBytes) break;
      final start = d.getUint32(at);
      final end = d.getUint32(at + 4);
      final glyph = d.getUint32(at + 8);
      if (end - start > 0x10000) continue;
      for (var c = start; c <= end; c++) {
        out[c] = glyph + (c - start);
      }
    }
    return out;
  }
}
