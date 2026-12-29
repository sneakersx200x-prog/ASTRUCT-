// Eq [6-35] p.6-44: the joint stiffness ratio, computed instead of entered.
//
//   alpha = SUM (E_c I_c / H_o)  over the columns meeting the joint
//         / SUM (E_c I_b / L_b)  over the beams meeting the joint
//
// E_c cancels, so the ratio is inertias over lengths and the grade does not
// enter it. The clause states the range on the same page: 10 for a pinned
// element and a minimum of 1 for a fully fixed one - and p.6-45, ب, gives 10 to
// a column end connected to a base not designed for moment.
//
// A joint with no beam has no denominator: alpha is infinite, which the page
// reads as the pinned limit of 10 rather than as a number to divide by zero.
// A joint whose beams have no design has no depth and therefore no alpha - null,
// not a guess.
import '../model/building_model.dart';
import 'effective_length.dart';

/// The two ratios at the ends of one column, top and bottom.
class JointAlpha {
  const JointAlpha({required this.top, required this.bottom});

  /// alpha at the top end and at the bottom end, or null when the joint could
  /// not be measured.
  final double? top;
  final double? bottom;

  bool get complete => top != null && bottom != null;
}

/// alpha at each end of one column, from the members meeting it.
///
/// [depthMmByLine] is the designed depth of each beam line; a line missing from
/// it is read from the model's own section, and a line with neither has no
/// alpha.
JointAlpha alphaAtEnds(
  BuildingModel model,
  ColumnNode column, {
  Map<String, int> depthMmByLine = const <String, int>{},
  Map<String, int> columnSideMmByCode = const <String, int>{},
}) {
  final double hGround = model.storeyHeights != null &&
          model.storeyHeights!.isNotEmpty
      ? model.storeyHeights!.first
      : model.storeyHeightM;
  final double hTypical = model.storeyHeights != null &&
          model.storeyHeights!.length > 1
      ? model.storeyHeights![1]
      : model.storeyHeightM;

  double columnI(String code, double hM) {
    final double sideM = (columnSideMmByCode[code] ?? model.columnSideM * 1000) /
        1000;
    return sideM * sideM * sideM * sideM / 12 / hM;
  }

  // The beams meeting this column, by line, with their own span.
  double beamSum = 0;
  var beamsSeen = 0;
  for (final BeamLine line in model.beamLines) {
    final int at = line.supports.indexWhere((ColumnNode c) => c.id == column.id);
    if (at < 0) continue;
    final int depthMm =
        depthMmByLine[line.name] ?? (model.beamDepthM * 1000).round();
    if (depthMm <= 0) continue;
    final double depthM = depthMm / 1000;
    // One width for every line, from the model: deck-main removed the per-line
    // width map because nothing wrote it and its one reader dropped every beam
    // from the bill. A joint does not get to bring it back.
    final double widthM = model.beamWidthMm / 1000;
    // The span on each side of this support: a beam end at a joint has a span,
    // and the joint's denominator is every beam end that arrives there.
    for (final int s in <int>[at - 1, at]) {
      if (s < 0 || s >= line.beams.length) continue;
      final double l = line.beams[s].spanM;
      if (l <= 0) continue;
      beamSum += widthM * depthM * depthM * depthM / 12 / l;
      beamsSeen++;
    }
  }

  // The columns meeting the joint: the one below and the one above, when they
  // exist. A base joint has one, a roof joint has one.
  final int firstFloor = column.fromFloor;
  final int lastFloor = column.toFloor ?? model.floors;
  double columnSum(double hM, int count) => columnI(column.id, hM) * count;

  double alphaFor({required bool atBase, required bool atTop}) {
    // No beam at the joint: the pinned limit of the page.
    if (beamSum <= 0) return kAlphaBaseNotDesignedForMoment;
    final double h = atBase ? hGround : hTypical;
    final int above = atTop ? 0 : 1;
    final int below = atBase ? 0 : 1;
    final int count = (above + below) < 1 ? 1 : (above + below);
    return columnSum(h, count) / beamSum;
  }

  final bool hasBelow = firstFloor > 1;
  final bool hasAbove = lastFloor < model.floors;
  // A base end is not a joint between a column and a beam: p.6-45, ب gives it
  // 10 unless the foundation is designed to resist moment, and an ordinary
  // footing is designed for the axial load. Where that is not known the answer
  // is 10 - the longer H_o, the safe direction - never the top end's alpha.
  final bool baseIsMomentResisting = model.foundationsDesignedForMoment;
  const double pinned = kAlphaBaseNotDesignedForMoment;
  return JointAlpha(
    top: beamsSeen == 0 ? pinned : alphaFor(atBase: false, atTop: !hasAbove),
    bottom: !hasBelow
        ? (baseIsMomentResisting
              ? (beamsSeen == 0
                    ? pinned
                    : alphaFor(atBase: true, atTop: false))
              : pinned)
        : (beamsSeen == 0 ? pinned : alphaFor(atBase: false, atTop: false)),
  );
}
