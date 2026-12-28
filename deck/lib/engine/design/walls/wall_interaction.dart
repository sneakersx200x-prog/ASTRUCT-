// A wall's interaction diagram, on the column section model the code sends it to.
//
// The wall's moment route is the column's: cl. 6-4-2 to 6-4-6, a rectangular
// section bent in its own plane. So the diagram is the same sweep the column
// diagram uses, with the wall's own numbers: the length is the depth in the
// direction of bending, the thickness the width, the vertical steel ratio the
// two curtains. Nothing here is a second model.
//
// What it is not: the wall's own capacity check, eq 6-56, which is an axial
// capacity and is what the walls screen runs. This diagram answers the other
// question - how much moment the wall carries at the axial it is holding - and
// it says nothing about the shear, which section 6-5 has one clause for and
// which no screen computes.

import 'dart:math' as math;

import '../misc/column_interaction.dart';
import './wall_engine.dart';

class WallInteraction {
  const WallInteraction({required this.section, required this.curve});

  /// The section the diagram was drawn for, built from the wall's own inputs.
  final ColumnSectionInput section;

  final ColumnInteractionCurve curve;

  /// A wall, bent in its own plane.
  ///
  /// [WallInput.rhoPct] is the vertical steel ratio in per cent of the concrete
  /// section; the bars are laid as two curtains, so the total steel is split
  /// evenly between the two faces and each face carries half of it. The end
  /// bars are the two corners the model puts its face groups at, which is what
  /// a wall's end reinforcement is.
  /// Null when the wall's section is not defined. A curve drawn on a zero
  /// thickness, a zero length or a zero ratio is a result for a wall that does
  /// not exist, and the four numbers used to fall back to 0 one at a time. The
  /// guard is here, once, at the top.
  static WallInteraction? of(
    WallInput wall,
    WallConfig config, {
    double barDiaMm = 16,
  }) {
    final t = wall.t, lw = wall.length, rho = wall.rhoPct;
    if (t == null || t <= 0 || lw == null || lw <= 0 || rho == null || rho <= 0) {
      return null;
    }
    final area = t * lw;
    final steel = rho / 100 * area;
    final barArea = math.pi * barDiaMm * barDiaMm / 4;

    // Bars per face, at least two, and never more than the model's 26 side
    // positions can hold.
    var perFace = (steel / 2 / barArea).round();
    if (perFace < 2) perFace = 2;
    if (perFace > 26) perFace = 26;

    final section = ColumnSectionInput(
      // In-plane bending: the length is the depth.
      depthMm: lw,
      widthMm: t,
      dPrimeMm: (config.cover) + config.dcs + barDiaMm / 2,
      faceBars: 2,
      sideBars: perFace,
      barDiaMm: barDiaMm,
      fcu: config.fcu,
      fy: config.fy,
    );
    return WallInteraction(
      section: section,
      curve: ColumnInteractionCurve.of(section),
    );
  }

  /// The wall's own demand, on the same pair the column diagram plots: the
  /// axial it carries and the in-plane moment it is asked for.
  ///
  /// Null when either number is missing. The two used to fall back to 0 one at
  /// a time, and a wall with no moment and no axial entered plotted the origin:
  /// zero utilisation, the most reassuring number on the page, about a wall
  /// nobody had stated a load for. Neither has a default - they are the
  /// engineer's two numbers.
  DemandReadout? demandOf(WallInput wall) {
    final m = wall.m2Knm;
    final n = wall.puKn;
    if (m == null || n == null) return null;
    return curve.demandAt(m, n);
  }
}
