// A two-way panel taken from the model, so the screen asks the model for its
// load instead of carrying a second copy of it.
//
// The spans come from the grid, the areal load from the load chain, and the
// continuity from where the panel sits: a panel at the edge of the plan has one
// side continuous, an interior one has all four. A design that guessed any of
// the three would be a panel for another building.
import '../../input/loads/load_model.dart';
import '../model/building_model.dart';
import 'slab_engine.dart';
import 'slab_two_way.dart';

/// The panel at grid position (i, j): the span between xSpans[i] and
/// xSpans[i+1], and ySpans[j] and ySpans[j+1].
///
/// Null when the model has no loads, no such panel, or no grades: the caller
/// names what is missing rather than showing a panel designed on nothing.
TwoWayDesign? twoWayPanelFromModel(
  BuildingModel model, {
  required int i,
  required int j,
  required double fcu,
  required double fy,
  double coverMm = 25,
  double barMm = 12,
}) {
  final LoadModel? loads = model.loads;
  if (loads == null) return null;
  final double? wu = loads.factoredKnm2;
  final double? dead = loads.totalDeadKnm2;
  final double? live = loads.liveKnm2;
  if (wu == null || dead == null || live == null) return null;
  // xSpans holds the span lengths, so the grid has one bay per span and the
  // last bay is at index length - 1. The guard used to be `i + 1 >= length`,
  // which refused that last bay: on a 2 x 2 grid three of the four bays came
  // back null while the continuity line below counted their neighbours
  // correctly, so the engine held two different ideas of how many bays there
  // are. `i >= length` is the one that matches the continuity count.
  if (i < 0 || i >= model.xSpans.length) return null;
  if (j < 0 || j >= model.ySpans.length) return null;
  final double sx = model.xSpans[i];
  final double sy = model.ySpans[j];
  final double shortSpan = sx < sy ? sx : sy;
  final double longSpan = sx < sy ? sy : sx;
  // Continuity: a side is continuous when there is a panel beyond it. The
  // edges of the plan are simply supported.
  // A side is continuous when there is a panel beyond it. The grid holds one
  // span fewer than it holds lines, so a panel i has a neighbour on its right
  // whenever i + 1 is still a span - `i + 1 < xSpans.length`, not `length - 1`,
  // which loses the neighbour of the last-but-one panel and gives an interior
  // panel a simply supported side it does not have.
  final int alongX = (i > 0 ? 1 : 0) + (i + 1 < model.xSpans.length ? 1 : 0);
  final int alongY = (j > 0 ? 1 : 0) + (j + 1 < model.ySpans.length ? 1 : 0);
  final int shortContinuity = sx < sy ? alongX : alongY;
  final int longContinuity = sx < sy ? alongY : alongX;
  return designTwoWaySolid(
    shortSpan: shortSpan,
    longSpan: longSpan,
    wuKnm2: wu,
    wDeadKnm2: dead,
    wLiveKnm2: live,
    fcu: fcu,
    fy: fy,
    coverMm: coverMm,
    barMm: barMm,
    shortContinuity: shortContinuity,
    longContinuity: longContinuity,
    thicknessOverrideMm: model.slabThicknessM * 1000,
  );
}

/// The one-way panel at grid position (i, j), for a bay whose long span is more
/// than twice its short one. Null under the same conditions as
/// [twoWayPanelFromModel].
PanelResult? oneWayPanelFromModel(
  BuildingModel model, {
  required int i,
  required int j,
  required double fcu,
  required double fy,
  double coverMm = 25,
  double barMm = 12,
}) {
  final LoadModel? loads = model.loads;
  if (loads == null) return null;
  final double? wu = loads.factoredKnm2;
  if (wu == null) return null;
  // xSpans holds the span lengths, so the grid has one bay per span and the
  // last bay is at index length - 1. The guard used to be `i + 1 >= length`,
  // which refused that last bay: on a 2 x 2 grid three of the four bays came
  // back null while the continuity line below counted their neighbours
  // correctly, so the engine held two different ideas of how many bays there
  // are. `i >= length` is the one that matches the continuity count.
  if (i < 0 || i >= model.xSpans.length) return null;
  if (j < 0 || j >= model.ySpans.length) return null;
  final double sx = model.xSpans[i];
  final double sy = model.ySpans[j];
  final bool xIsShort = sx < sy;
  final double span = xIsShort ? sx : sy;
  final double other = xIsShort ? sy : sx;
  // A side is continuous when there is a panel beyond it. The grid holds one
  // span fewer than it holds lines, so a panel i has a neighbour on its right
  // whenever i + 1 is still a span - `i + 1 < xSpans.length`, not `length - 1`,
  // which loses the neighbour of the last-but-one panel and gives an interior
  // panel a simply supported side it does not have.
  final int alongX = (i > 0 ? 1 : 0) + (i + 1 < model.xSpans.length ? 1 : 0);
  final int alongY = (j > 0 ? 1 : 0) + (j + 1 < model.ySpans.length ? 1 : 0);
  return designOneWayPanel(
    spanM: span,
    otherSpanM: other,
    wu: wu,
    fcu: fcu,
    fy: fy,
    thickness: model.slabThicknessM * 1000,
    cover: coverMm,
    barDiameter: barMm,
    continuity: xIsShort ? alongX : alongY,
  );
}
