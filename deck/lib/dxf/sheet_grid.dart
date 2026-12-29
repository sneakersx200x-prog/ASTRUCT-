import 'dart:math' as math;

import '../engine/design/model/axis_names.dart';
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
    // 180 units: the plate re-sets a drawing's words to its own size, and at
    // 120 an axis letter printed 1.8 mm - under the 2 mm a workshop reads.
    this.textHeightMm = 180,
    this.overshootMm = 900,
    this.axisRoomMm = 320,
  });

  /// The axis positions, in drawing units, in the order they are numbered.
  final List<double> xs;
  final List<double> ys;

  /// The radius of the bubble, and the height of the letter in it, in units.
  final double bubbleMm;
  final double textHeightMm;

  /// How far past the last axis the lines run, in units.
  final double overshootMm;

  /// The number an axis carries: 1, 2, 3 along x; A, B, C along y. The names
  /// live in `axis_names.dart`, because the plan's card names the same axis and
  /// two implementations of one grid is how a card and a sheet disagree.
  static String numberAt(int i) => xAxisName(i);

  /// The letter an axis carries: A..Z, then AA, AB, .. AZ, BA, .. ZZ, AAA.
  ///
  /// Counted in base twenty-six without a zero digit, the way a column is
  /// lettered: the twenty-seventh axis is AA and not A1. The old rule appended
  /// the round to the letter, so axis 27 printed 'A1' - a name that reads as a
  /// grid tag or a plate number, and a name that is not the one the tag on the
  /// column beside it says.
  static String letterAt(int i) => yAxisName(i);


  /// How far the axes run past the plan's own edge, in units: a fixed distance,
  /// not a share of the sheet.
  ///
  /// They used to run to the drawing area's edge, which on a plan that fills a
  /// fifth of the sheet drew four long lines across white paper and left the
  /// bubbles stuck to the drawing. A fixed distance is right whether the plan is
  /// large or small.
  final double axisRoomMm;

  /// The order going out from the plan: the plan, its partial chain, the overall
  /// chain, the end of the axis, the bubble. A chain that lands past the axis end
  /// puts its numbers under the bubbles.
  void draw(
    DxfDocument doc, {
    required ({double minX, double maxX, double minY, double maxY}) around,
    String layer = 'dims',
    String textLayer = 'text',
  }) {
    if (xs.isEmpty || ys.isEmpty) return;
    final leftTo = math.min(around.minX, xs.first) - axisRoomMm;
    final rightTo = math.max(around.maxX, xs.last) + axisRoomMm;
    final bottomTo = math.min(around.minY, ys.first) - axisRoomMm;
    final topTo = math.max(around.maxY, ys.last) + axisRoomMm;

    // The lines first, so a bubble is drawn over its own axis and not under the
    // next one.
    // A centre line, not a continuous one: the axis of a member is drawn broken
    // so it is never mistaken for an edge of concrete.
    // The axis stops at the bubble and starts again on the far side: a line
    // drawn through the bubble crosses the number set inside it, and the guard
    // reads that as a dimension line over a label - which, on paper, is what it
    // looks like.
    for (final x in xs) {
      doc.line(x, bottomTo + bubbleMm, x, topTo - bubbleMm,
          layer: layer, lineType: 'CENTER');
    }
    for (final y in ys) {
      doc.line(leftTo + bubbleMm, y, rightTo - bubbleMm, y,
          layer: layer, lineType: 'CENTER');
    }

    // A bubble at each end of each axis: the reader standing at the head of a
    // large plan cannot follow a number that is only under it, and the one at
    // the left cannot follow a letter that is only on the left.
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

  /// The room a dimension chain has inside the axes: the caller lays its chains
  /// out within this, so no chain lands under a bubble.
  /// The room a chain has between the plan and the bubble's own edge: the
  /// bubble's radius, plus a gap a number can be read across. It used to be a
  /// fraction of the axis room (0.8), which put the chain inside the bubble -
  /// on S-02 the bay chain's line ran through every axis number at 64 units
  /// from the bubble's centre, and the bubble's radius is 300.
  double get chainRoomMm =>
      math.max(60, axisRoomMm - bubbleMm - 60);
}
