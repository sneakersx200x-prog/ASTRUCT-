// A wall's distributed steel as bars: one diameter and one spacing, per face.
//
// The wall engines give the steel as an area - "As >= 2400 mm2" or "300 mm2 per
// metre" - and an area is not a detail: 0.30 % of a 200 mm wall is six 12 mm
// bars a metre or nine 10 mm ones, the same percentage and two different walls
// on site. This file turns the area into the call a fixer sets out, once, so the
// walls screen, the report and any schedule read one answer instead of each
// choosing its own.
//
// The rules are the code's own, each with the page it was read from:
//
//   6-5-2-2-1 (printed p.6-61)    vertical: bar >= 10 mm, spacing <= 250 mm
//   6-5-2-2   (printed p.6-62)    horizontal: bar >= 8 mm and not under a
//                                 quarter of the vertical bar, spacing <= 200 mm
//   6-8-3-3-1-ب (printed p.6-91)  vertical, seismic: bar >= 10 mm, <= 200 mm
//   6-8-3-3-2-ب (printed p.6-91)  horizontal, seismic: bar >= 10 mm, <= 200 mm
//
// So a wall's maximum spacing is a printed number and it is not the app's own
// min(3t, 300): the clause prints 250 mm on the vertical steel and 200 mm on the
// horizontal, and the seismic chapter tightens the vertical to 200 mm. Where a
// wall is in the seismic system the tighter one governs, because 6-8-3-1-ب
// (printed p.6-90) lets the provisions of 6-5 be used only within the limits of
// 6-8.
//
// Both faces carry the same bar at the same spacing. A wall's steel is two
// curtains and the areas the clauses print are totals over the two faces, so
// the requirement is halved once, here, and the area the call provides is
// doubled back to the total the design asked for.
//
// The minimum is applied to the choice, not printed beside it: the caller hands
// this file the area the design requires - already the larger of the 6-5
// minimum, the seismic floor and whatever the wall carries - and what comes back
// is a bar at a spacing that carries it. A row that prints "As,min = 381 mm2/m"
// and no bar leaves the reader to do the arithmetic the app was asked to do.
//
// The number of bars along the wall is here too, as one function, because the
// drawing and the schedule both print it: the S-12 plate drew 33 bars a face
// and its own schedule said 35, and a table that counts differently from the
// lines beside it is a table a fixer cannot check. The bar marks and the lap
// lengths are still absent: this file is the engine's answer to "which bar, at
// what spacing, and how many", not a schedule.

import 'dart:math' as math;

import '../../input/tools/bar_schedule.dart' show barDiameters;
import '../../input/tools/bar_spacing.dart';

/// The diameters a wall's steel is chosen from: the app's own list, plus 8 mm.
///
/// 6-5-2-2 (printed p.6-62) puts the horizontal bar's floor at 8 mm, and his own
/// sheet already details 8 mm secondary steel; the vertical floor of 10 mm in
/// 6-5-2-2-1 removes the 8 from that direction on its own.
const List<double> wallBarDiameters = <double>[
  8,
  10,
  12,
  16,
  19,
  22,
  25,
  28,
  32,
];

/// The tightest a wall bar is set out at, mm: the hand-set floor the rest of the
/// app uses. A spacing under the bar itself is not a wall anyone can build, so
/// the floor a choice is held to is the larger of this and the diameter.
const double wallMinSpacingMm = 50;

/// Which of the wall's two steel directions a call is for. The two are separate
/// requirements on separate areas and separate spacing limits, so they are two
/// calls and never one averaged pair.
enum WallSteelFace { vertical, horizontal }

/// One bar call for a wall's distributed steel: the bar, the spacing, and the
/// area it came from.
class WallBarCall {
  const WallBarCall({
    required this.face,
    required this.diameterMm,
    required this.spacingMm,
    required this.requiredTotalMm2PerM,
    required this.maxSpacingMm,
    required this.maxSpacingClause,
    required this.minBarMm,
    required this.areaBasis,
    required this.placed,
    required this.maxProvidedPerFaceMm2PerM,
  });

  /// Which direction this call is for.
  final WallSteelFace face;

  /// The bar, mm, and its spacing, mm. Zero on a refusal, where nothing is
  /// placed and [maxProvidedPerFaceMm2PerM] carries what the closest
  /// arrangement would have given.
  final double diameterMm;
  final double spacingMm;

  /// The area the design asked for, mm2 per metre of the run and over both
  /// faces together - the number this call has to carry.
  final double requiredTotalMm2PerM;

  /// The ceiling on the spacing, mm, and the clause that printed it.
  final double maxSpacingMm;
  final String maxSpacingClause;

  /// The floor on the bar, mm, and where it came from.
  final double minBarMm;

  /// Which requirement set the area: the 6-5 minimum, the seismic floor, or the
  /// ratio the wall carries. In words, because a reader checking the bar needs
  /// to know which number it was sized for.
  final String areaBasis;

  /// False when no bar of the schedule carries the area within the spacing
  /// rules. The call then prints nothing and the shortfall says by how much.
  final bool placed;

  /// On a refusal, the most any allowed bar gives at the tightest spacing.
  final double maxProvidedPerFaceMm2PerM;

  /// The area one face needs, mm2 per metre of the run.
  double get requiredPerFaceMm2PerM => requiredTotalMm2PerM / 2;

  /// What one face carries, mm2 per metre: one bar's area over its spacing,
  /// computed from the bar and the spacing and never copied from the
  /// requirement.
  double get providedPerFaceMm2PerM =>
      placed ? providedMm2PerM(diameterMm, spacingMm) : 0;

  /// What the two faces carry together, mm2 per metre.
  double get providedTotalMm2PerM => 2 * providedPerFaceMm2PerM;

  /// True when the call carries at least the area it was made for.
  bool get satisfiesDesign =>
      placed && providedPerFaceMm2PerM + 1e-9 >= requiredPerFaceMm2PerM;

  /// The area the call is short of, mm2 per metre over one face. Zero when it
  /// carries what was asked. On a refusal it is measured against the most any
  /// bar of the schedule gives, which is the number the row prints: the
  /// shortfall against nothing placed would only repeat the requirement.
  double get shortfallPerFaceMm2PerM {
    if (satisfiesDesign) return 0;
    final carried = placed
        ? providedPerFaceMm2PerM
        : maxProvidedPerFaceMm2PerM;
    return math.max(0, requiredPerFaceMm2PerM - carried);
  }

  /// How a bar is called on a drawing: T12@200. Empty on a refusal.
  String get call =>
      placed ? 'T${diameterMm.toStringAsFixed(0)}@${spacingMm.toStringAsFixed(0)}' : '';

  /// The whole row in one line: the bar, what it carries, what was asked, and
  /// the spacing ceiling with its clause.
  String get note {
    final faceName = face == WallSteelFace.vertical ? 'vertical' : 'horizontal';
    if (!placed) {
      return 'FAIL no $faceName bar of the schedule carries '
          '${requiredPerFaceMm2PerM.toStringAsFixed(0)} mm2/m a face within '
          '${maxSpacingMm.toStringAsFixed(0)} mm spacing ($maxSpacingClause) - '
          'the most any bar gives at ${wallMinSpacingMm.toStringAsFixed(0)} mm is '
          '${maxProvidedPerFaceMm2PerM.toStringAsFixed(0)} mm2/m, short by '
          '${shortfallPerFaceMm2PerM.toStringAsFixed(0)} mm2/m. The wall needs a '
          'thicker section or a smaller area';
    }
    // A bar that lands exactly on the printed ceiling has no margin: the next
    // millimetre of load moves it. That belongs in the row's own text, not in a
    // chip: this sentence is what reaches the report, the DXF and the check
    // screen, and a note that lives in one of them is missing from the other two.
    final atCeiling = (spacingMm - maxSpacingMm).abs() < 0.5;
    // OK means the row passes, and the row passes on two numbers: the area the
    // call carries and the spacing it is set out at. The prefix used to follow
    // the area alone, so a bar at 200 mm under a 180 mm ceiling printed
    // "OK ... spacing 200 <= 180 mm" over a verdict of FAIL - the row's own
    // sentence disagreeing with the row's own state.
    final withinCeiling = spacingMm <= maxSpacingMm + 1e-9;
    final ok = satisfiesDesign && withinCeiling;
    return '${ok ? 'OK' : 'FAIL'} $call each face - '
        '${providedPerFaceMm2PerM.toStringAsFixed(0)} mm2/m a face '
        '(${providedTotalMm2PerM.toStringAsFixed(0)} both faces) against '
        '${requiredPerFaceMm2PerM.toStringAsFixed(0)} required a face; '
        'bar ${diameterMm.toStringAsFixed(0)} >= ${minBarMm.toStringAsFixed(0)} mm, '
        'spacing ${spacingMm.toStringAsFixed(0)} <= ${maxSpacingMm.toStringAsFixed(0)} mm '
        '($maxSpacingClause)${atCeiling ? ' - the spacing is ON the ceiling, no margin' : ''} '
        '- $areaBasis';
  }
}

/// The bar and spacing for one direction of a wall's distributed steel.
///
/// [requiredTotalMm2PerM] is the area the design requires per metre of the run,
/// over BOTH faces; the choice is made per face on half of it, because the two
/// curtains are the same.
///
/// The smallest diameter that can carry the area inside the spacing rules wins,
/// the same way the slab's and the stair's calls are made: the spacing for a
/// diameter is set out on the 25 mm grid rounded DOWN (a wider spacing carries
/// less steel), capped at [maxSpacingMm], and floored at the larger of the
/// hand-set 50 mm and the bar. A diameter whose spacing would fall below the
/// floor cannot carry the area at a buildable spacing and is passed over.
WallBarCall chooseWallDistributedBars({
  required WallSteelFace face,
  required double requiredTotalMm2PerM,
  required double maxSpacingMm,
  required String maxSpacingClause,
  required double minBarMm,
  required String areaBasis,
  List<double> allowedMm = wallBarDiameters,
  double minSpacingMm = wallMinSpacingMm,
}) {
  final requiredPerFace = requiredTotalMm2PerM / 2;
  final candidates = allowedMm.where((d) => d + 1e-9 >= minBarMm).toList()
    ..sort();

  // No area asked for: the widest the clause allows, on the smallest bar. This
  // is the row a wall with no steel requirement yet prints, and it is the
  // ceiling rather than a bar count invented to fill it.
  if (requiredPerFace <= 0) {
    final d = candidates.isEmpty ? 0.0 : candidates.first;
    return WallBarCall(
      face: face,
      diameterMm: d,
      spacingMm: d == 0 ? 0 : maxSpacingMm,
      requiredTotalMm2PerM: requiredTotalMm2PerM,
      maxSpacingMm: maxSpacingMm,
      maxSpacingClause: maxSpacingClause,
      minBarMm: minBarMm,
      areaBasis: areaBasis,
      placed: d != 0,
      maxProvidedPerFaceMm2PerM: d == 0
          ? 0
          : providedMm2PerM(d, maxSpacingMm),
    );
  }

  var mostAnyGives = 0.0;
  for (final d in candidates) {
    final ideal = 1000 * barAreaMm2(d) / requiredPerFace;
    final rounded = roundDownToGrid(ideal, BarGrid.setout25,
        what: 'the wall bar spacing');
    final capped = math.min(rounded, maxSpacingMm);
    final floor = math.max(minSpacingMm, d);
    // Below the floor the bar cannot be set out tight enough to carry the
    // area: this diameter is out, and a larger one is tried.
    if (capped < floor) {
      final atFloor = providedMm2PerM(d, floor);
      if (atFloor > mostAnyGives) mostAnyGives = atFloor;
      continue;
    }
    final provided = providedMm2PerM(d, capped);
    if (provided > mostAnyGives) mostAnyGives = provided;
    if (provided + 1e-9 < requiredPerFace) continue;
    return WallBarCall(
      face: face,
      diameterMm: d,
      spacingMm: capped,
      requiredTotalMm2PerM: requiredTotalMm2PerM,
      maxSpacingMm: maxSpacingMm,
      maxSpacingClause: maxSpacingClause,
      minBarMm: minBarMm,
      areaBasis: areaBasis,
      placed: true,
      maxProvidedPerFaceMm2PerM: provided,
    );
  }

  // Nothing in the schedule carries it. The refusal keeps the numbers, so the
  // row can say what the spacing allows against what is needed instead of
  // printing the largest bar as if it were a design.
  return WallBarCall(
    face: face,
    diameterMm: 0,
    spacingMm: 0,
    requiredTotalMm2PerM: requiredTotalMm2PerM,
    maxSpacingMm: maxSpacingMm,
    maxSpacingClause: maxSpacingClause,
    minBarMm: minBarMm,
    areaBasis: areaBasis,
    placed: false,
    maxProvidedPerFaceMm2PerM: mostAnyGives,
  );
}

/// The two calls for one wall: the vertical curtain and the horizontal one, each
/// on its own area, its own bar floor and its own spacing ceiling.
class WallBars {
  const WallBars({required this.vertical, required this.horizontal});

  final WallBarCall vertical;
  final WallBarCall horizontal;

  /// True when both directions found a bar.
  bool get placed => vertical.placed && horizontal.placed;

  /// True when both directions carry what their designs asked for.
  bool get satisfiesDesign =>
      vertical.satisfiesDesign && horizontal.satisfiesDesign;
}

/// The vertical spacing ceiling for a wall, mm, and the clause that printed it.
///
/// 250 mm is 6-5-2-2-1 (printed p.6-61). A wall in the seismic system takes
/// 200 mm from 6-8-3-3-1-ب (printed p.6-91) instead, because the tighter of the
/// two governs; a wall nobody has classified takes the seismic ceiling as a
/// stand-in and the row says so, which is the same stance the thickness floor of
/// 6-8-3-2 already takes.
({double mm, String clause, bool assumed}) wallVerticalMaxSpacing(bool? seismicWall) {
  if (seismicWall == false) {
    return (mm: 250.0, clause: '6-5-2-2-1 p.6-61', assumed: false);
  }
  return (
    mm: 200.0,
    clause: '6-8-3-3-1-ب ⁦p.6-91⁩',
    assumed: seismicWall == null,
  );
}

/// The horizontal spacing ceiling for a wall, mm, and the clause that printed
/// it.
///
/// 6-5-2-2-2 «التسليح الأفقي», printed p.6-62 and read there at 600 dpi with the
/// footer «صفحة رقم: ٦٢-٦» seen: «يجب ألا تزيد المسافة بين التسليح الأفقي على
/// ١٥ مرة قطر السيخ الرأسي أو ٢٠٠ مم أيهما أصغر». So the ceiling is 15 d_b of
/// the VERTICAL bar, capped at 200 mm - and it is the vertical bar that sets it,
/// not the horizontal one being spaced. The app printed a flat 200 mm and said
/// the clause printed it: on a 10 mm vertical bar the page allows 150 mm, and a
/// 200 mm call was looser than the code on every bar under 13.33 mm, which is
/// the range the app's own floors sit in.
///
/// 6-8-3-3-2-ب (printed p.6-91) prints 200 mm for a wall in the seismic system,
/// and 6-8-3-1-ب lets 6-5 be used only within 6-8's limits - so a seismic wall
/// takes the smaller of the two as well: 150 mm on a 10 mm vertical bar, not
/// 200. The two clauses do not disagree; one of them is always the tighter.
({double mm, String clause, bool fromFifteen}) wallHorizontalMaxSpacing({
  required bool? seismicWall,
  required double verticalBarMm,
}) {
  // With no vertical bar there is nothing to scale 15 d_b from; the cap alone
  // stands, and a wall with no vertical bar is refused by its own row.
  if (verticalBarMm <= 0) {
    return (
      mm: 200.0,
      clause: seismicWall == false ? '6-5-2-2-2 p.6-62' : '6-8-3-3-2-ب ⁦p.6-91⁩',
      fromFifteen: false,
    );
  }
  final double fifteen = 15.0 * verticalBarMm;
  if (fifteen < 200.0) {
    return (mm: fifteen, clause: '6-5-2-2-2 p.6-62', fromFifteen: true);
  }
  return (
    mm: 200.0,
    clause: seismicWall == false ? '6-5-2-2-2 p.6-62' : '6-8-3-3-2-ب ⁦p.6-91⁩',
    fromFifteen: false,
  );
}

/// The bar floors, mm: 10 mm on the vertical from 6-5-2-2-1 (p.6-61) and from
/// 6-8-3-3-1-ب; on the horizontal, 8 mm from 6-5-2-2 (p.6-62) raised to 10 mm by
/// 6-8-3-3-2-ب, and never under a quarter of the vertical bar (6-5-2-2).
/// 6-5-2-2-1 (printed p.6-61) prints one floor for the vertical bar, 10 mm, and
/// 6-8-3-3-1-ب prints the same 10 mm, so the floor does not vary with anything
/// the engine knows. It used to take the seismic flag and ignore it; a function
/// with an input it does not read invites the next reader to change the input
/// and expect a change.
double wallVerticalMinBar() => 10.0;

double wallHorizontalMinBar(bool? seismicWall, double verticalBarMm) {
  final floor = seismicWall == false ? 8.0 : 10.0;
  return math.max(floor, 0.25 * verticalBarMm);
}

/// Both calls for a wall, from the areas its design requires.
///
/// [verticalRequiredTotalMm2PerM] is the total vertical steel over both faces
/// per metre of the wall's length, and [horizontalRequiredTotalMm2PerM] the
/// total horizontal steel over both faces per metre of its height. The caller
/// has already taken the larger of the 6-5 minimum, the seismic floor and the
/// ratio the wall carries: this file does not decide what the wall needs, only
/// which bar carries it.
///
/// [verticalBarMm] is the vertical bar the wall actually carries when that is
/// not the one chosen here - the horizontal bar may not be under a quarter of
/// it (6-5-2-2, p.6-62). Left null, the vertical call's own bar is the term.
WallBars wallBarsFor({
  required double verticalRequiredTotalMm2PerM,
  required double horizontalRequiredTotalMm2PerM,
  required bool? seismicWall,
  required String verticalAreaBasis,
  required String horizontalAreaBasis,
  double? verticalBarMm,
}) {
  final vCeiling = wallVerticalMaxSpacing(seismicWall);
  final vertical = chooseWallDistributedBars(
    face: WallSteelFace.vertical,
    requiredTotalMm2PerM: verticalRequiredTotalMm2PerM,
    maxSpacingMm: vCeiling.mm,
    maxSpacingClause: vCeiling.clause,
    minBarMm: wallVerticalMinBar(),
    areaBasis: verticalAreaBasis,
  );
  // The horizontal ceiling is read off the VERTICAL bar (6-5-2-2-2, p.6-62),
  // so the vertical call is made first and its bar is the term - the bar the
  // wall is detailed with when the caller states one, and the one chosen here
  // otherwise.
  final hCeiling = wallHorizontalMaxSpacing(
    seismicWall: seismicWall,
    verticalBarMm: verticalBarMm ?? vertical.diameterMm,
  );
  final horizontal = chooseWallDistributedBars(
    face: WallSteelFace.horizontal,
    requiredTotalMm2PerM: horizontalRequiredTotalMm2PerM,
    maxSpacingMm: hCeiling.mm,
    maxSpacingClause: hCeiling.clause,
    minBarMm: wallHorizontalMinBar(
      seismicWall,
      verticalBarMm ?? vertical.diameterMm,
    ),
    areaBasis: horizontalAreaBasis,
  );
  return WallBars(vertical: vertical, horizontal: horizontal);
}

/// The area per metre of the run, over both faces, from a total area over a
/// length - the shape the wall engines hold their steel in.
double wallAreaPerMetre({
  required double totalMm2,
  required double lengthMm,
}) => lengthMm > 0 ? totalMm2 / lengthMm * 1000 : 0;

/// The first bar's offset from the face: the cover, plus half a diameter so the
/// bar's own surface sits on the cover line and not through it.
double wallBarEdgeMm({required double coverMm, required double diaMm}) =>
    coverMm + diaMm / 2;

/// The bars one face holds across [lengthMm] at [spacingMm].
///
/// Counted from the first bar a cover and a half diameter in to the last that
/// still fits inside the same edge at the other end. The drawing plots exactly
/// these bars and the schedule counts exactly these, so the two cannot state
/// different numbers for one wall.
int wallBarCount({
  required double lengthMm,
  required double coverMm,
  required double diaMm,
  required double spacingMm,
}) {
  final edge = wallBarEdgeMm(coverMm: coverMm, diaMm: diaMm);
  final usable = lengthMm - 2 * edge;
  if (spacingMm <= 0 || usable < 0) return 0;
  return (usable / spacingMm).floor() + 1;
}
