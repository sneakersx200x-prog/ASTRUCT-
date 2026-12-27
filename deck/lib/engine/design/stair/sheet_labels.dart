// Where every label on a view goes, and why.
//
// Three rules, and they are here rather than in anybody's head because the
// first version of this file broke the second one and made the sheet worse:
//
//   1. THE SCALE IS A FUNCTION OF THE BODY ONLY. The concrete and the steel
//      decide the scale; a label never does, before or after. A scale that
//      depends on its own labels is a drawing that lies to the reader: he
//      measures with a rule and reads a number the table does not carry.
//
//   2. THE BAND IS RESERVED BY THE SHEET, NOT BY THE VIEW. The view is drawn
//      inside a rectangle, and a fixed band on each side of it is the labels'
//      room. The band is a paper measure, so it does not move when the scale
//      changes.
//
//   3. A LABEL THAT DOES NOT FIT IS SHORTENED OR LISTED, NEVER PUSHED OUT
//      without end. A label pushed outward to clear its neighbour drags the
//      view's box with it, and the next pass pushes the next one further.
//
// Everything here is in points on the paper, because the band is a paper
// measure; the millimetres of the drawing are the caller's business.

import 'dart:math' as math;

import './stair_drawings.dart';

/// One label, placed on the paper.
class PlacedLabel {
  const PlacedLabel({
    required this.text,
    required this.anchorX,
    required this.anchorY,
    required this.left,
    required this.top,
    required this.width,
    required this.size,
    this.balloon,
    this.mask = false,
  });

  final String text;

  /// The point on the drawing the label is about, in points inside the view.
  final double anchorX, anchorY;

  /// The label's box on the paper, relative to the view's own top-left corner.
  final double left, top, width, size;

  /// Set when the label did not fit its band: the number drawn at the anchor,
  /// with the words printed in the table under the view. A label is never cut -
  /// a cut label looks complete and is not.
  final int? balloon;

  /// True for a dimension's figure: it sits on its own line and needs a white
  /// box behind it so the line does not run through the digits.
  final bool mask;

  bool get isBalloon => balloon != null;

  double get right => left + width;
  double get bottom => top + size * 1.35;

  bool overlaps(PlacedLabel o) =>
      !isBalloon &&
      !o.isBalloon &&
      left < o.right - 0.5 &&
      o.left < right - 0.5 &&
      top < o.bottom - 0.5 &&
      o.top < bottom - 0.5;
}

/// The labels of one view, laid out in its band.
class SheetLabelLayout {
  const SheetLabelLayout({required this.placed, required this.listed});

  /// Every label that found a place in the band.
  final List<PlacedLabel> placed;

  /// The labels that did not fit, in the order they should be printed under the
  /// view. A list is still readable; a label on top of another is not.
  final List<String> listed;

  /// [band] is the width of the label band on each side, in points. [widthPt]
  /// and [heightPt] are the body's own size, which the scale came from and
  /// which nothing here may change.
  static SheetLabelLayout of(
    StairView view, {
    required double widthPt,
    required double heightPt,
    required double ptPerMm,
    required double band,
  }) {
    final b = bodyBounds(view);
    double xPt(double x) => (x - b.minX) * ptPerMm;
    double yPt(double y) => heightPt - (y - b.minY) * ptPerMm;

    final heights = view.texts.map((t) => t.heightMm).toList()..sort();
    final bodyMm = heights.isEmpty ? 42.0 : heights[heights.length ~/ 2];

    // A view that writes a dimension twice - once as a dimension and once as
    // a note - would print the figure twice, and the second copy would take the
    // room the first one needed. The dimension owns its own number.
    final dimTexts = {for (final d in view.dims) d.text};
    final raw = <(String, double, double)>[
      for (final t in view.texts)
        if (!dimTexts.contains(t.text)) (t.text, xPt(t.at.x), yPt(t.at.y)),
    ];

    final left = <PlacedLabel>[];
    final right = <PlacedLabel>[];
    final balloons = <PlacedLabel>[];
    final listed = <String>[];
    // Text height on the paper. The one-unit rule - a label as tall as the
    // view's own text at the view's scale - is right about hierarchy and wrong
    // at the bottom: at 1:40 a 45 mm stair text is 3.2 pt, a millimetre, which
    // is not a label. So the rule holds between a paper floor and a paper
    // ceiling, and what does not fit the band goes to the table in full.
    final size = math.max(5.5, math.min(9.0, bodyMm * ptPerMm));
    final room = band - 4;
    for (final (text, ax, ay) in raw) {
      final want = text.length * size * 0.55;
      if (want > room) {
        // Too long for the band: a balloon at the point and a line in the
        // table. Never a cut label.
        final n = listed.length + 1;
        listed.add('$n  ·  $text');
        balloons.add(PlacedLabel(
          text: text,
          anchorX: ax,
          anchorY: ay,
          left: ax,
          top: ay,
          width: 9,
          size: 6,
          balloon: n,
        ));
        continue;
      }
      final label = PlacedLabel(
        text: text,
        anchorX: ax,
        anchorY: ay,
        left: 0,
        top: 0,
        width: want,
        size: size,
      );
      (ax < widthPt / 2 ? left : right).add(label);
    }

    final placed = <PlacedLabel>[];

    bool free(PlacedLabel c) {
      for (final p in placed) {
        final ph = p.size * 1.35, ch = c.size * 1.35;
        const air = 1.5;
        if (c.left < p.left + p.width + air &&
            p.left < c.left + c.width + air &&
            c.top < p.top + ph + air &&
            p.top < c.top + ch + air) {
          return false;
        }
      }
      return true;
    }

    // A balloon sits on its own point. Two points close together would print
    // two circles on top of each other, so a balloon that lands on another is
    // lifted in a short column: it keeps its own anchor and its own leader.
    for (final b in balloons) {
      var cand = b;
      var lift = 0.0;
      var tries = 0;
      // A balloon belongs on its point. It moves in a short column to get off
      // its neighbour, and keeps its own leader: a numbered balloon with a long
      // leader is readable, two balloons printed on each other are not.
      while (!free(cand) && tries < 12) {
        lift -= b.size * 1.8;
        cand = PlacedLabel(
          text: b.text,
          anchorX: b.anchorX,
          anchorY: b.anchorY,
          left: b.left,
          top: b.top + lift,
          width: b.width,
          size: b.size,
          balloon: b.balloon,
        );
        tries++;
      }
      placed.add(cand);
    }
    final gap = math.max(1.5, size * 0.35);
    for (final (side, group) in [(-1, left), (1, right)]) {
      group.sort((a, b) => a.anchorY.compareTo(b.anchorY));
      final total =
          group.fold<double>(0, (a, l) => a + l.size * 1.35 + gap);
      if (total > heightPt + 1) {
        // Too many for the band: they go to the list under the view, all of
        // them, so the reader is never told half the labels are missing.
        listed.addAll(group.map((l) => l.text));
        continue;
      }
      var y = 0.0;
      for (final l in group) {
        final want = l.anchorY - l.size * 0.9;
        y = math.max(want, y);
        if (y + l.size * 1.35 > heightPt) {
          listed.add(l.text);
          continue;
        }
        placed.add(PlacedLabel(
          text: l.text,
          anchorX: l.anchorX,
          anchorY: l.anchorY,
          left: side < 0 ? -2 - l.width : widthPt + 2,
          top: y,
          width: l.width,
          size: l.size,
        ));
        y += l.size * 1.35 + gap;
      }
    }
    // A dimension's figure sits on its own line. In the band it was a number
    // with no line to belong to, which is a sheet that looks measured and
    // cannot be measured. It is centred on the line's midpoint and slid along
    // the line, then to the far side of it, until it is clear of every label
    // already placed; a figure that still has no room becomes a balloon and a
    // line in the table, never a figure printed on top of another.
    for (final d in view.dims) {
      final dx = d.b.x - d.a.x, dy = d.b.y - d.a.y;
      final len = math.sqrt(dx * dx + dy * dy);
      if (len < 1e-6) continue;
      final ux = dx / len, uy = dy / len;
      final nx = -uy, ny = ux;
      final want = d.text.length * size * 0.55;
      final mx = (d.a.x + d.b.x) / 2 + nx * d.offset;
      final my = (d.a.y + d.b.y) / 2 + ny * d.offset;
      PlacedLabel at(double along, double across) {
        final cx = xPt(mx + ux * along + nx * across);
        final cy = yPt(my + uy * along + ny * across);
        return PlacedLabel(
          text: d.text,
          anchorX: xPt(mx),
          anchorY: yPt(my),
          // A figure may sit outside the body, in the band: that is where a
          // drawing puts a dimension too long for its own line. It is still
          // held inside the cell, and the free-space check keeps it off the
          // notes that share the band.
          left: (cx - want / 2).clamp(-band, math.max(0.0, widthPt + band - want)),
          top: cy - size * 1.15,
          width: want,
          size: size,
          mask: true,
        );
      }

      PlacedLabel? chosen;
      // Along its own line first, then beside it: a short dimension such as a
      // riser has no room for its figure inside its own length, and a figure
      // pushed out past the end of its line is still a figure on that line.
      // Near the midpoint first. A figure that walks to the end of its line is
      // still "on its line" and no longer reads as that line's number, so the
      // slide stays inside a quarter of the length before the figure gives up
      // and becomes a balloon with a table line.
      for (final along in [
        0.0,
        -len * 0.12,
        len * 0.12,
        -len * 0.25,
        len * 0.25,
      ]) {
        for (final across in [
          0.0,
          size * 1.15,
          -size * 1.15,
          size * 2.4,
          -size * 2.4,
        ]) {
          final c = at(along, across);
          if (free(c)) {
            chosen = c;
            break;
          }
        }
        if (chosen != null) break;
      }
      if (chosen != null) {
        placed.add(chosen);
        continue;
      }
      final n = listed.length + 1;
      listed.add('$n  ·  ${d.text}');
      placed.add(PlacedLabel(
        text: d.text,
        anchorX: xPt(mx),
        anchorY: yPt(my),
        left: xPt(mx),
        top: yPt(my),
        width: 9,
        size: 6,
        balloon: n,
      ));
    }

    return SheetLabelLayout(placed: placed, listed: listed);
  }

  /// The drawing's body: the concrete and the steel, the marks and the
  /// dimension lines - and no text. This is what the scale is chosen from.
  static SheetBodyBounds bodyBounds(StairView v) {
    var minX = double.infinity, maxX = -double.infinity;
    var minY = double.infinity, maxY = -double.infinity;
    void see(double x, double y, [double r = 0]) {
      minX = math.min(minX, x - r);
      maxX = math.max(maxX, x + r);
      minY = math.min(minY, y - r);
      maxY = math.max(maxY, y + r);
    }

    for (final s in v.segs) {
      see(s.a.x, s.a.y);
      see(s.b.x, s.b.y);
    }
    for (final c in v.circles) {
      see(c.centre.x, c.centre.y, c.diaMm / 2);
    }
    for (final a in v.arrows) {
      see(a.from.x, a.from.y);
      see(a.to.x, a.to.y);
    }
    for (final d in v.dims) {
      final dx = d.b.x - d.a.x, dy = d.b.y - d.a.y;
      final len = math.sqrt(dx * dx + dy * dy);
      final nx = len < 1e-6 ? 0.0 : -dy / len;
      final ny = len < 1e-6 ? 0.0 : dx / len;
      see(d.a.x, d.a.y);
      see(d.b.x, d.b.y);
      see(d.a.x + nx * d.offset, d.a.y + ny * d.offset);
      see(d.b.x + nx * d.offset, d.b.y + ny * d.offset);
    }
    if (minX > maxX) return const SheetBodyBounds(0, 0, 1, 1);
    return SheetBodyBounds(minX, minY, maxX, maxY);
  }
}

class SheetBodyBounds {
  const SheetBodyBounds(this.minX, this.minY, this.maxX, this.maxY);
  final double minX, minY, maxX, maxY;
}
