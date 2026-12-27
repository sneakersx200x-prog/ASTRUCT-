import 'dart:math' as math;

import 'dxf_document.dart';

/// The axes of a plan, drawn once for every plan in the set.
///
/// A plan of footings, of columns, of beams and of slabs all stand on the same
/// grid, and each of them needs it numbered: a tag that says 'C3' is a place,
/// and a place nobody can find on the sheet is a tag a man guesses at. Drawn
/// four times by four writers it is four sets of mistakes; drawn here it is one.
///
/// The numbers run along one direction and the letters along the other, every
/// axis runs out past the plan to the edge of the drawing area, and a bubble
/// sits at each end of it.
///
/// The order going out from the plan is the one a reader's eye follows: the
/// plan, its partial dimension chain, the overall chain, the axes, the bubbles.
/// The axes stand [roomMm] clear of the plan so a chain has room inside them; a
/// chain drawn outside the axes puts its numbers under the bubbles, and a
/// number under a bubble is a number nobody reads. The digits and the letters are symbols, not words: the
/// axis a man calls '3' is 3 on every sheet in every language.
class SheetGrid {
  const SheetGrid({
    required this.xs,
    required this.ys,
    this.bubbleMm = 300,
    this.textHeightMm = 120,
    this.overshootMm = 900,
  });

  /// The axis positions, in drawing units, in the order they are numbered.
  final List<double> xs;
  final List<double> ys;

  /// The radius of the bubble, and the height of the letter in it, in units.
  final double bubbleMm;
  final double textHeightMm;

  /// How far past the last axis the lines run, in units.
  final double overshootMm;

  /// The number an axis carries: 1, 2, 3 along x; A, B, C along y.
  static String numberAt(int i) => '${i + 1}';

  static String letterAt(int i) {
    // A..Z, then AA, AB: a grid longer than twenty-six lines is a building, and
    // a building is numbered rather than stopped.
    final base = String.fromCharCode(65 + (i % 26));
    final round = i ~/ 26;
    return round == 0 ? base : '$base$round';
  }

  /// Where the bubbles stand, in units from the plan's own edge: the room the
  /// plan has to leave for them, and the line a dimension chain must stay
  /// inside. A chain drawn outside the axes puts its numbers under the bubbles.
  double get roomMm => math.max(bubbleMm, textHeightMm) * 2.4;

  void draw(
    DxfDocument doc, {
    required double leftTo,
    required double rightTo,
    required double bottomTo,
    required double topTo,
    String layer = 'dims',
    String textLayer = 'text',
  }) {
    if (xs.isEmpty || ys.isEmpty) return;

    // The lines first, so a bubble is drawn over its own axis and not under the
    // next one.
    for (final x in xs) {
      doc.line(x, bottomTo, x, topTo, layer: layer);
    }
    for (final y in ys) {
      doc.line(leftTo, y, rightTo, y, layer: layer);
    }

    // A bubble at each end of each axis: the reader standing at the top of a
    // large plan cannot follow a number that is only under it, and the one at
    // the left cannot follow a letter that is only on the left. Four edges, and
    // an axis is read from whichever one he is standing at.
    for (var i = 0; i < xs.length; i++) {
      final x = xs[i];
      for (final y in [bottomTo, topTo]) {
        doc.circle(x, y, bubbleMm, layer: layer);
        doc.text(
          numberAt(i),
          x: x - textHeightMm * 0.32 * numberAt(i).length,
          y: y - textHeightMm * 0.35,
          heightMm: textHeightMm,
          layer: textLayer,
        );
      }
    }
    for (var i = 0; i < ys.length; i++) {
      final y = ys[i];
      for (final x in [leftTo, rightTo]) {
        doc.circle(x, y, bubbleMm, layer: layer);
        doc.text(
          letterAt(i),
          x: x - textHeightMm * 0.32 * letterAt(i).length,
          y: y - textHeightMm * 0.35,
          heightMm: textHeightMm,
          layer: textLayer,
        );
      }
    }
  }

  /// How far the grid reaches past its own axes, so a plan can be laid out with
  /// room for the bubbles at its foot and its left.
  static double bubbleRoom(double bubbleMm, double textHeightMm) =>
      math.max(bubbleMm, textHeightMm) * 2;
}
