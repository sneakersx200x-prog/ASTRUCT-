// The checks a DXF has to pass before it is called readable, in one place so
// both guards run the same code: the one that builds every sheet itself, and
// the one that builds the project's real set.
//
// These are geometry and file-structure checks, not opinions. A text box that
// overlaps another is a label nobody can read; a text crossed by a bar is a
// dimension that points at nothing; a duplicate handle is a file AutoCAD
// repairs on open, and the repair can drop what it could not place.

import 'dart:math' as math;

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/plate_kernel/claude/bar_schedule_table.dart';

class DxfText {
  DxfText(
    this.text,
    this.x,
    this.y,
    this.height,
    this.rotation,
    this.layer,
    this.align, [
    this.valign = 0,
  ]);
  final String text;
  final double x, y, height, rotation;
  final String layer;

  /// The DXF horizontal alignment: 0 left, 1 centre, 2 right. A right-aligned
  /// text occupies the space to the left of its point, and a guard that forgets
  /// that reports overlaps that are not there.
  final int align;

  /// The DXF vertical alignment: 0 baseline, 1 bottom, 2 middle, 3 top.
  ///
  /// The reader ignored it, so every text was boxed upward from its insertion
  /// point whatever the file said. A view's label is written with alignment 3 -
  /// the words hang below the point - and the rule under the label therefore
  /// fell inside a box the guard had built the wrong way up, which is how nine
  /// labels came back "crossed by a title line" on a sheet where the rule is
  /// under them.
  final int valign;

  /// How wide this text prints, in the drawing's own units.
  ///
  /// Measured with the same advance table the schedule table lays its columns
  /// out with - one measure of a word in this tree, not two. The flat 0.7 per
  /// character this used to use made the guard report 183 problems on a stair
  /// sheet that had one: it under-measured wide letters and counted every
  /// escaped glyph as its escape text (an escaped o-slash is one character, not
  /// eight).
  double get width {
    // A DXF writes a non-ASCII character as an escape, and that is one glyph.
    final shown = text.replaceAllMapped(
      RegExp(r'\\U\+([0-9A-Fa-f]{4})'),
      (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)),
    );
    return BarScheduleTable.textWidthMm(shown, height);
  }

  /// The box, axis-aligned, in the drawing's own coordinates. A rotated text's
  /// box is its rotated corners' bounding box, which is the area it occupies.
  ({double l, double b, double r, double t}) get box {
    // The corners in the word's own frame, then turned about the insertion
    // point: the file states the alignment in the text's frame, so a middle
    // aligned word turned 90 degrees hangs half its width to the side, not half
    // its height below. Offsetting in the sheet's axes and swapping the extents
    // afterwards put a rotated dimension's box a word's width away from the
    // dimension it belongs to.
    final rad = rotation * math.pi / 180;
    final cos = math.cos(rad), sin = math.sin(rad);
    final w = width, h = height;
    final dx = switch (align) {
      1 => -w / 2,
      2 => -w,
      _ => 0.0,
    };
    final dy = switch (valign) {
      2 => -h / 2,
      3 => -h,
      _ => 0.0,
    };
    double left = double.infinity, right = -double.infinity;
    double low = double.infinity, high = -double.infinity;
    for (final (double u, double v) in <(double, double)>[
      (dx, dy),
      (dx + w, dy),
      (dx + w, dy + h),
      (dx, dy + h),
    ]) {
      final px = x + u * cos - v * sin;
      final py = y + u * sin + v * cos;
      if (px < left) left = px;
      if (px > right) right = px;
      if (py < low) low = py;
      if (py > high) high = py;
    }
    return (l: left, b: low, r: right, t: high);
  }
}

class DxfLine {
  DxfLine(this.x1, this.y1, this.x2, this.y2, this.layer);
  final double x1, y1, x2, y2;
  final String layer;
}

List<(int, String)> dxfPairs(String text) {
  final lines = text.split('\n');
  final out = <(int, String)>[];
  // A group code line is a number; a value line need not be. Stepping two at a
  // time misaligns the whole file at the first empty value, so a line that is
  // not a code moves the reader forward by one instead.
  var i = 0;
  while (i + 1 < lines.length) {
    final code = int.tryParse(lines[i].trim());
    if (code == null) {
      i++;
      continue;
    }
    out.add((code, lines[i + 1]));
    i += 2;
  }
  return out;
}

({List<DxfText> texts, List<DxfLine> lines}) readDxf(String dxf) {
  final p = dxfPairs(dxf);
  final texts = <DxfText>[];
  final lines = <DxfLine>[];
  for (var i = 0; i < p.length; i++) {
    if (p[i].$1 != 0) continue;
    final type = p[i].$2;
    if (type == 'TEXT') {
      double x = 0, y = 0, h = 0, rot = 0;
      var s = '';
      var layer = '';
      var align = 0;
      var valign = 0;
      for (var j = i + 1; j < p.length && !(p[j].$1 == 0); j++) {
        final c = p[j].$1, v = p[j].$2;
        if (c == 10) x = double.tryParse(v) ?? x;
        if (c == 20) y = double.tryParse(v) ?? y;
        if (c == 40) h = double.tryParse(v) ?? h;
        if (c == 50) rot = double.tryParse(v) ?? rot;
        if (c == 1) s = v;
        if (c == 8) layer = v;
        if (c == 72) align = int.tryParse(v.trim()) ?? 0;
        if (c == 73) valign = int.tryParse(v.trim()) ?? 0;
      }
      texts.add(DxfText(s, x, y, h, rot, layer, align, valign));
    }
    if (type == 'LINE') {
      double x1 = 0, y1 = 0, x2 = 0, y2 = 0;
      var layer = '';
      for (var j = i + 1; j < p.length && !(p[j].$1 == 0); j++) {
        final c = p[j].$1, v = p[j].$2;
        if (c == 10) x1 = double.tryParse(v) ?? x1;
        if (c == 20) y1 = double.tryParse(v) ?? y1;
        if (c == 11) x2 = double.tryParse(v) ?? x2;
        if (c == 21) y2 = double.tryParse(v) ?? y2;
        if (c == 8) layer = v;
      }
      lines.add(DxfLine(x1, y1, x2, y2, layer));
    }
  }
  return (texts: texts, lines: lines);
}

/// The boxes the exporter laid under the words, as the four corners of a SOLID
/// on the MASK layer, in polygon order.
///
/// A word sitting inside a hatch is a word the hatch runs through - unless the
/// exporter put paper under it first, which is what the mask is. The guard has
/// to see the mask, or the fix and the complaint would both be in the file with
/// neither of them true.
List<List<({double x, double y})>> readMasks(String dxf) {
  final p = dxfPairs(dxf);
  final out = <List<({double x, double y})>>[];
  for (var i = 0; i < p.length; i++) {
    if (p[i].$1 != 0 || p[i].$2 != 'SOLID') continue;
    final c = <int, double>{};
    var layer = '';
    for (var j = i + 1; j < p.length && p[j].$1 != 0; j++) {
      final code = p[j].$1;
      if (code == 8) {
        layer = p[j].$2;
      } else if (code == 10 || code == 20 || code == 11 || code == 21 ||
          code == 12 || code == 22 || code == 13 || code == 23) {
        c[code] = double.tryParse(p[j].$2.trim()) ?? 0;
      }
    }
    if (layer != 'MASK') continue;
    // 1, 2, 4, 3 is the order a SOLID is written in; as a polygon it is 1, 2, 3, 4.
    out.add(<({double x, double y})>[
      (x: c[10] ?? 0, y: c[20] ?? 0),
      (x: c[11] ?? 0, y: c[21] ?? 0),
      (x: c[13] ?? 0, y: c[23] ?? 0),
      (x: c[12] ?? 0, y: c[22] ?? 0),
    ]);
  }
  return out;
}

/// True when the box sits inside one of the mask quads.
bool masked(
  ({double l, double b, double r, double t}) box,
  List<List<({double x, double y})>> masks,
) {
  for (final m in masks) {
    if (m.length != 4) continue;
    final xs = <double>[for (final q in m) q.x];
    final ys = <double>[for (final q in m) q.y];
    final double l = xs.reduce((a, b) => a < b ? a : b);
    final double r = xs.reduce((a, b) => a > b ? a : b);
    final double b = ys.reduce((a, b) => a < b ? a : b);
    final double t = ys.reduce((a, b) => a > b ? a : b);
    if (box.l >= l - 1e-6 &&
        box.r <= r + 1e-6 &&
        box.b >= b - 1e-6 &&
        box.t <= t + 1e-6) {
      return true;
    }
  }
  return false;
}

/// True when the segment passes through the box without ending in it.
bool crossesLine(DxfLine ln, ({double l, double b, double r, double t}) box) {
  const steps = 60;
  var inside = 0;
  for (var k = 1; k < steps; k++) {
    final f = k / steps;
    final x = ln.x1 + (ln.x2 - ln.x1) * f;
    final y = ln.y1 + (ln.y2 - ln.y1) * f;
    if (x > box.l && x < box.r && y > box.b && y < box.t) inside++;
  }
  return inside >= 2;
}

bool boxesIntersect(
  ({double l, double b, double r, double t}) a,
  ({double l, double b, double r, double t}) b,
) => a.l < b.r && b.l < a.r && a.b < b.t && b.b < a.t;

/// Every problem this drawing has: overlapping texts, texts crossed by a line
/// that is not their leader, and handles used twice. Empty means it passed.
/// The A3 the sheets print on, at 1:100: 420 x 297 mm, 6 mm margin. Text and
/// lines are checked against it, so a note that runs off the paper is a
/// problem the guard reports rather than something a reader has to notice.
const frameL = 600.0, frameB = 900.0, frameR = 41400.0, frameT = 29100.0;

List<String> sheetProblems(
  String dxf, {
  String name = 'sheet',

  /// True when this drawing is a sheet measured on the paper it prints on: the
  /// paper's frame and the 2.5 mm floor both apply. An element drawing at its
  /// own scale is not one of these, so it is checked for overlaps and crossings
  /// only - the checks it was always held to.
  bool printed = false,

  /// The frame of the paper this sheet prints on. The default is A3 at 1:100;
  /// an A2 sheet passes its own.
  double left = frameL,
  double bottom = frameB,
  double right = frameR,
  double top = frameT,

  /// How many of this drawing's units make one printed millimetre.
  ///
  /// The 2 mm floor is a rule about paper, and the default frame above is A3 at
  /// 1:100 - a drawing where 200 units print as 2 mm. A sheet whose DXF is
  /// already in printed millimetres passes 1, and one at another scale passes
  /// its own. The number was written into the check as 200, so every word on a
  /// millimetre drawing was "under 2.0 mm" and 170 of 183 complaints on one
  /// stair sheet were that single mistake.
  double unitsPerMm = 100,
}) {
  final problems = <String>[];
  final doc = readDxf(dxf);

  // Text is measured by its own width, not by the point it is anchored at: a
  // note anchored inside the frame with a metre of words runs off the paper,
  // and an anchor-only check calls that fine.
  for (final t in doc.texts) {
    final box = t.box;
    if (printed &&
        (box.r > right || box.l < left || box.t > top || box.b < bottom)) {
      problems.add(
        '$name: "${t.text}" at (${t.x.round()},${t.y.round()}) '
        'runs past the frame (${box.l.round()}..${box.r.round()}, '
        '${box.b.round()}..${box.t.round()})',
      );
    }
    if (printed && t.height < 2.0 * unitsPerMm) {
      problems.add(
        '$name: "${t.text}" is '
        '${(t.height / unitsPerMm).toStringAsFixed(2)} mm high, under 2.0 mm',
      );
    }
  }
  for (final ln in doc.lines) {
    if (printed &&
        (ln.x1 < left ||
            ln.x1 > right ||
            ln.x2 < left ||
            ln.x2 > right ||
            ln.y1 < bottom ||
            ln.y1 > top ||
            ln.y2 < bottom ||
            ln.y2 > top)) {
      problems.add(
        '$name: a ${ln.layer} line runs past the frame '
        '(${ln.x1.round()},${ln.y1.round()})-(${ln.x2.round()},${ln.y2.round()})',
      );
    }
  }

  for (var i = 0; i < doc.texts.length; i++) {
    for (var j = i + 1; j < doc.texts.length; j++) {
      final a = doc.texts[i], b = doc.texts[j];
      if (boxesIntersect(a.box, b.box)) {
        problems.add(
          '$name: "${a.text}" at (${a.x.round()},${a.y.round()}) '
          'overlaps "${b.text}" at (${b.x.round()},${b.y.round()})',
        );
      }
    }
  }

  final masks = readMasks(dxf);
  for (final t in doc.texts) {
    final box = t.box;
    // Paper under the word: the exporter masks every word it draws, and a line
    // under the mask never reaches the glyphs.
    if (masked(box, masks)) continue;
    for (final ln in doc.lines) {
      bool inside(double x, double y) =>
          x > box.l && x < box.r && y > box.b && y < box.t;
      if (inside(ln.x1, ln.y1) || inside(ln.x2, ln.y2)) continue;
      if (ln.layer == 'DIMS') continue;
      // A label's own rule is not a crossing. The composer underlines a view's
      // name with a horizontal line that runs the width of the words and sits
      // on their baseline: its two ends are outside the text box, so the
      // crossing test read it as a line through the label and nine of the
      // eleven complaints on the stair sheet were that one shape.
      final bool underline =
          (ln.y1 - ln.y2).abs() < 1e-6 &&
          (ln.y1 - box.b).abs() < 1e-6 &&
          math.min(ln.x1, ln.x2) <= box.l + 1e-6 &&
          math.max(ln.x1, ln.x2) >= box.r - 1e-6;
      if (underline) continue;
      if (crossesLine(ln, box)) {
        problems.add(
          '$name: "${t.text}" at (${t.x.round()},${t.y.round()}) '
          'is crossed by a ${ln.layer} line',
        );
      }
    }
  }

  final handles = [
    for (final e in dxfPairs(dxf))
      if (e.$1 == 5 || e.$1 == 105) e.$2,
  ];
  final seen = <String>{};
  for (final h in handles) {
    if (!seen.add(h)) problems.add('$name: handle $h is used twice');
  }
  if (handles.isEmpty) problems.add('$name: no handles at all');

  return problems;
}

// ---------------------------------------------------------------------------
// Colour: a printed sheet is read on white paper, often on a printer that has
// one colour in it. The palette is therefore a small, fixed set, and colour
// says what a line IS: black geometry, red main bars, blue links, green
// secondary steel, orange words, khaki for a conflict shown as an area.
//
// Yellow is not in it. Yellow is AutoCAD's default model-space colour, and on
// white paper it is nearly invisible - the one thing a shop drawing must never
// be.

/// One layer as the file itself declares it.
class DxfLayerRecord {
  DxfLayerRecord(this.name, this.color, this.lineWeight, this.trueColor);
  final String name;
  final int color;

  /// The printed width in hundredths of a mm, or -3 for the drawing's default.
  final int lineWeight;

  /// The layer's 24-bit RGB, when it carries one, or null.
  final int? trueColor;
}

/// One entity, by the type it is and the layer it is on.
class DxfEntityRecord {
  DxfEntityRecord(this.type, this.layer, this.color);
  final String type;
  final String layer;

  /// The entity's own colour, or null when it takes its layer's.
  final int? color;
}

/// The records of the LAYER table, by layer name.
Map<String, DxfLayerRecord> dxfLayers(String dxf) {
  final p = dxfPairs(dxf);
  final out = <String, DxfLayerRecord>{};
  for (var i = 0; i < p.length; i++) {
    if (p[i].$1 != 0 || p[i].$2.trim() != 'LAYER') continue;
    var name = '';
    var color = -1;
    var weight = -3;
    int? rgb;
    for (var j = i + 1; j < p.length && p[j].$1 != 0; j++) {
      final c = p[j].$1, v = p[j].$2.trim();
      if (c == 2) name = v;
      if (c == 62) color = int.tryParse(v) ?? color;
      if (c == 370) weight = int.tryParse(v) ?? weight;
      if (c == 420) rgb = int.tryParse(v);
    }
    if (name.isNotEmpty) out[name] = DxfLayerRecord(name, color, weight, rgb);
  }
  return out;
}

/// The records that are not entities: tables, blocks, the file's own sections.
const Set<String> _notAnEntity = {
  'SECTION', 'ENDSEC', 'EOF', 'TABLE', 'ENDTAB', 'BLOCK', 'ENDBLK', //
  'BLOCK_RECORD', 'LAYER', 'STYLE', 'LTYPE', 'VPORT', 'APPID', 'DIMSTYLE',
  'DICTIONARY',
  'ACDBDICTIONARYWDFLT', 'ACDBPLACEHOLDER', 'LAYOUT', 'CLASS', 'CLASSES',
};

/// Every entity the file draws, with the layer and colour it carries.
List<DxfEntityRecord> dxfEntities(String dxf) {
  final p = dxfPairs(dxf);
  final out = <DxfEntityRecord>[];
  for (var i = 0; i < p.length; i++) {
    if (p[i].$1 != 0) continue;
    final type = p[i].$2.trim();
    if (type.isEmpty || _notAnEntity.contains(type)) continue;
    var layer = '';
    int? color;
    for (var j = i + 1; j < p.length && p[j].$1 != 0; j++) {
      final c = p[j].$1, v = p[j].$2.trim();
      if (c == 8) layer = v;
      // 0 and 256 are BYBLOCK and BYLAYER: the layer decides, which is what
      // these drawings use everywhere.
      if (c == 62) {
        final n = int.tryParse(v);
        if (n != null && n != 0 && n != 256) color = n;
      }
    }
    out.add(DxfEntityRecord(type, layer, color));
  }
  return out;
}

/// The grey a colour prints as on a greyscale plot: its luminance, the way a
/// monochrome printer turns a colour into a shade. 0 is black, 255 is white.
int printGrey(int rgb) {
  final r = (rgb >> 16) & 0xFF, g = (rgb >> 8) & 0xFF, b = rgb & 0xFF;
  return (0.299 * r + 0.587 * g + 0.114 * b).round();
}

/// The RGB an AutoCAD colour index stands for, for the indices this palette
/// uses. 7 is white in the table and black on the paper the sheet is printed
/// on, so it maps to black.
int aciRgb(int aci) => switch (aci) {
  1 => 0xFF0000,
  3 => 0x00FF00,
  5 => 0x0000FF,
  7 => 0x000000,
  30 => 0xFF7F00,
  _ => 0x000000,
};

/// The grey a layer prints at on a greyscale plot: its true colour's luminance,
/// or its index's when it carries none.
int layerPrintGrey(DxfLayerRecord l) =>
    printGrey(l.trueColor ?? aciRgb(l.color));

/// The band a warning's grey has to fall in to be a middle grey on a greyscale
/// print: dark enough not to fade into white paper, light enough not to read as
/// an ordinary black line.
const int kDxfWarnGreyMin = 60, kDxfWarnGreyMax = 160;

/// The narrowest line a warning may be drawn on, in hundredths of a mm.
const int kDxfWarnFloorWeight = 35;

/// Every colour problem on a sheet: a colour outside the palette, a layer a
/// drawing uses without declaring, or a warning that will not print.
List<String> colorProblems(String dxf, {String name = 'sheet'}) {
  final problems = <String>[];
  final layers = dxfLayers(dxf);

  for (final l in layers.values) {
    // The mask layer is the paper the sheet is printed on, written white on
    // purpose: it is not a colour a plotter draws with, so the palette does not
    // apply to it.
    if (l.name == 'MASK') continue;
    if (kDxfBannedColors.contains(l.color)) {
      problems.add(
        '$name: layer ${l.name} is colour ${l.color}, '
        'which is not on a printed sheet',
      );
    } else if (!kDxfPalette.contains(l.color)) {
      problems.add(
        '$name: layer ${l.name} is colour ${l.color}, '
        'outside the palette',
      );
    }
    if (l.name == 'WARN') {
      final rgb = l.trueColor;
      if (rgb == null) {
        problems.add(
          '$name: layer ${l.name} is the warning colour by index '
          'only, and that index prints as a pale olive',
        );
      } else {
        final grey = printGrey(rgb);
        if (grey < kDxfWarnGreyMin || grey > kDxfWarnGreyMax) {
          problems.add(
            '$name: layer ${l.name} prints grey $grey on a '
            'greyscale plot, outside $kDxfWarnGreyMin..$kDxfWarnGreyMax',
          );
        }
      }
      if (l.lineWeight < kDxfWarnFloorWeight) {
        problems.add(
          '$name: layer ${l.name} is a warning at '
          '${l.lineWeight / 100} mm, under the '
          '${kDxfWarnFloorWeight / 100} mm a warning needs',
        );
      }
    }
  }

  for (final e in dxfEntities(dxf)) {
    final layer = layers[e.layer];
    if (layer == null) {
      problems.add(
        '$name: a ${e.type} sits on layer "${e.layer}", '
        'which the file never declares',
      );
      continue;
    }
    if (e.layer == 'MASK') continue;
    final color = e.color ?? layer.color;
    if (!kDxfPalette.contains(color)) {
      problems.add(
        '$name: a ${e.type} on ${e.layer} prints colour $color, '
        'outside the palette',
      );
    }
  }
  return problems;
}

/// The layer names the sheet actually draws on.
Set<String> layersInUse(String dxf) => {
  for (final e in dxfEntities(dxf)) e.layer,
};
