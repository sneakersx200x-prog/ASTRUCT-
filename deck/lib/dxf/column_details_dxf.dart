import 'dart:math' as math;

import '../engine/design/column/column_engine.dart';
import 'dxf_document.dart';

// The column details: one section per section the column engine designed.
//
// The engine designs a group for every column and every band - twenty-four of
// them on a three-bay, five-storey building - and most of those groups are the
// same section. Drawing one detail per group would be twenty-four drawings of
// four shapes, and the sheet would read as twenty-four different columns. So the
// sections are taken once each, and each carries the codes it serves: the tag is
// the list, not an invented type mark.
//
// The bars are placed from the engine's own two counts, per face, and the
// arrangement is the one those counts were computed from: `2*(barsPerFaceB +
// barsPerFaceH) - 4` bars round the perimeter, the four corners counted once.
// The engine's total is that sum, so the drawing and the schedule agree by
// construction rather than by a number typed twice - and when the total is not
// that sum the section says so instead of drawing a bar nobody can count.
//
// Nothing is invented: the section, the bar diameter, the two counts, the link
// diameter and the cover are the engine's, and a group whose numbers do not
// agree is drawn with a note, not with a guess.
class ColumnDetailsDxf {
  const ColumnDetailsDxf({
    required this.groups,
    required this.coverMm,
    this.perRow = 3,
    this.title = 'COLUMN DETAILS',
  });

  final List<ColumnGroupResult> groups;

  /// The cover the engine designed the links at, from ColumnsConfig.coverMm.
  final double coverMm;

  /// How many sections stand in a row before the next row starts.
  final int perRow;

  final String title;

  static const String _outline = 'outline';
  static const String _steel = 'steel';
  static const String _text = 'text';

  /// The section a group is drawn at: the four numbers the drawing shows. Two
  /// groups with the same four are the same detail.
  static String shapeOf(ColumnGroupResult g) =>
      '${g.bMm.toStringAsFixed(0)}x${g.hMm.toStringAsFixed(0)}'
      '|${g.barCount}|${g.barDiaMm.toStringAsFixed(0)}'
      '|${g.stirrupDiaMm.toStringAsFixed(0)}';

  /// One entry per distinct section, in the order the engine settled them, each
  /// with the groups it is drawn for. This is the list the plate draws.
  List<({ColumnGroupResult section, List<String> codes})> get sections {
    final order = <String>[];
    final first = <String, ColumnGroupResult>{};
    final codes = <String, List<String>>{};
    for (final g in groups) {
      final k = shapeOf(g);
      if (!first.containsKey(k)) {
        order.add(k);
        first[k] = g;
        codes[k] = <String>[];
      }
      codes[k]!.add(g.code);
    }
    return [
      for (final k in order) (section: first[k]!, codes: codes[k]!),
    ];
  }

  double get _widest => groups.fold(0.0, (a, g) => math.max(a, math.max(g.bMm, g.hMm)));

  /// The height a line of text is set at on this plate, from the widest section:
  /// a note sized from a constant is a note that runs across the next section
  /// when the sections are small.
  double get textHeightMm => (_widest * 0.09).clamp(40.0, 120.0);

  /// The codes a section serves, per line under it.
  static const int codesPerLine = 4;

  /// The most lines of codes any one section carries: the cell has to be tall
  /// enough for the tallest, or the last section's codes land on the section
  /// below it.
  int get _maxCodeLines => sections.fold<int>(
      1, (a, d) => math.max(a, (d.codes.length / codesPerLine).ceil()));

  /// One cell of the grid the sections stand in, model units.
  double get cellW => _widest + textHeightMm * 6;
  double get cellH => _widest + textHeightMm * (4.4 + 1.2 * _maxCodeLines + 2);

  /// The bars of one section, as positions round the perimeter, corners counted
  /// once: the left and right faces carry [ColumnGroupResult.barsPerFaceB] each,
  /// the top and bottom the rest of [ColumnGroupResult.barsPerFaceH].
  ///
  /// The arrangement is the engine's own: `2*b + 2*h - 4` bars.
  List<({double x, double y})> barPositions(ColumnGroupResult g) {
    final b = g.bMm, h = g.hMm;
    final inset = coverMm + g.stirrupDiaMm + g.barDiaMm / 2;
    final out = <({double x, double y})>[];
    final nB = math.max<int>(2, g.barsPerFaceB);
    final nH = math.max<int>(2, g.barsPerFaceH);
    // The two faces of length h: left and right, corners included.
    for (var i = 0; i < nB; i++) {
      final y = inset + (h - 2 * inset) * (nB == 1 ? 0.5 : i / (nB - 1));
      out.add((x: inset, y: y));
      out.add((x: b - inset, y: y));
    }
    // The two faces of length b: top and bottom, corners already placed.
    for (var i = 1; i < nH - 1; i++) {
      final x = inset + (b - 2 * inset) * (i / (nH - 1));
      out.add((x: x, y: inset));
      out.add((x: x, y: h - inset));
    }
    return out;
  }

  /// The count the arrangement gives, which the schedule's row has to agree with.
  int arrangedCount(ColumnGroupResult g) {
    final b = math.max<int>(2, g.barsPerFaceB);
    final h = math.max<int>(2, g.barsPerFaceH);
    return 2 * b + 2 * h - 4;
  }

  DxfDocument build({bool sheet = true}) {
    final doc = DxfDocument(title: title);
    doc.layer(_outline, kDxfBlack, lineWeightMm: 0.35);
    // The steel is never heavier than the concrete it sits in: a bar drawn at
    // the member's own weight reads as an edge of the member.
    doc.layer(_steel, kDxfBlack, lineWeightMm: 0.18);
    doc.layer(_text, kDxfBlack, lineWeightMm: 0.18);

    final t = textHeightMm;
    final drawn = sections;
    for (var i = 0; i < drawn.length; i++) {
      final col = i % perRow;
      final row = i ~/ perRow;
      final x0 = col * cellW;
      final y0 = -row * cellH;
      _section(doc, drawn[i].section, drawn[i].codes, x0, y0, t);
    }
    return doc;
  }

  void _section(DxfDocument doc, ColumnGroupResult g, List<String> codes,
      double x0, double y0, double t) {
    final b = g.bMm, h = g.hMm;
    // The concrete, then the link inside it at the cover.
    doc.rect(x0, y0, b, h, layer: _outline);
    final c = coverMm;
    doc.rect(x0 + c, y0 + c, b - 2 * c, h - 2 * c, layer: _steel);

    // The bars, at the diameter the engine designed.
    final r = g.barDiaMm / 2;
    for (final p in barPositions(g)) {
      doc.circle(x0 + p.x, y0 + p.y, r, layer: _steel);
    }

    // The size and the bars first, then the codes this section serves: the
    // section is what a man sets out, and the codes are where he finds it.
    doc.text('${b.toStringAsFixed(0)} × ${h.toStringAsFixed(0)}',
        x: x0, y: y0 - t * 1.6, heightMm: t, layer: _text);
    doc.text('${arrangedCount(g)} φ${g.barDiaMm.toStringAsFixed(0)}',
        x: x0, y: y0 - t * 3.0, heightMm: t * 0.9, layer: _text);
    // The codes, wrapped: a column of twenty-four codes on one line runs across
    // the section beside it.
    var y = y0 - t * 4.4;
    // A wrap of zero codes a line never advances: one code a line is a layout,
    // a zero is a hang.
    final int per = codesPerLine < 1 ? 1 : codesPerLine;
    for (final (int i, String _) in codes.indexed) {
      if (i % per != 0) continue;
      final end = math.min(i + per, codes.length);
      doc.text(codes.sublist(i, end).join('  '),
          x: x0, y: y, heightMm: t * 0.85, layer: _text);
      y -= t * 1.2;
    }

    // A section whose bars do not add up to the engine's own count is drawn as
    // the engine's faces say and says so: a drawing that quietly differs from
    // the schedule is worse than one that names the difference.
    if (arrangedCount(g) != g.barCount) {
      doc.text(
          'REVIEW: ${arrangedCount(g)} bars drawn, the engine counts ${g.barCount}',
          x: x0, y: y - t * 0.6, heightMm: t * 0.8, layer: _text);
    }
  }
}
