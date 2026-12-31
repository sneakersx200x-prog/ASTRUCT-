// The slab's crack width, on the beam's own check.
//
// cl. 4-3-2 p.4-66 and Eq [4-83] to [4-85] p.4-67 apply to a reinforced element
// with a tension face, and pages 4-66 to 4-70 carry no exemption: not for a
// slab thicker than 160 mm, not for exposure section 3 or 4, not for a live
// load above 5 kN/m2, not for fy above 420. The check is on every slab, so the
// app has to make it on every slab.
//
// The arithmetic is not written again here. A one-metre strip of slab is a
// rectangular section, and `beamCrack` already computes the width for one: a
// second copy of Eq 4-83 to 4-85 is a second place for a sign to go wrong. What
// this file does is turn the panel into that strip - the steel per metre into a
// bar count, the panel's service moment into the strip's - and hand it over.
//
// The limit is Table 4-12 p.4-69 through the exposure section, and the section
// has no default: with none entered the row is not computed and names the
// field, because the loosest class would pass a slab that is over its limit.
import 'dart:math' as math;

import '../../input/project/crack_section.dart';
import '../../input/tools/crack_width.dart';
import '../../results/check.dart';
import '../../results/crack_card.dart';
import '../beam/beam_crack.dart';
import 'slab_two_way.dart';

/// The row id the tab and the page both use.
const String kSlabCrackRowId = 'slab_crack';

/// One bar's area, mm2.
double _barAreaMm2(double diaMm) => math.pi * diaMm * diaMm / 4;

/// The bars a metre of slab carries, as a count of the design's own bar.
///
/// A count and not an area because the width is computed on the bars that are
/// there: 210 mm2/m is five T12 or three T16, and the two crack differently.
int _barsPerMetre(double asMm2PerM, double barDiaMm) {
  final double one = _barAreaMm2(barDiaMm);
  if (one <= 0) return 0;
  return math.max(1, (asMm2PerM / one).ceil());
}

/// The strip's service moment, kNm per metre: the ultimate moment the design
/// computed, scaled by the ratio of the service load to the factored one. The
/// panel's coefficients do not change with the load, so the ratio is exact.
double? _serviceMomentKnm(TwoWayDesign d) {
  if (d.wuKnm2 <= 0 || d.serviceLoadKnm2 <= 0) return null;
  final double ratio = d.serviceLoadKnm2 / d.wuKnm2;
  return d.mPosShort * ratio;
}

/// The crack check on one panel's short direction, as the beam's own result.
///
/// Null when the panel carries no thickness, no steel or no service load to
/// compute a moment from: those are the fields the row names.
BeamCrackResult? slabCrackResult(TwoWayDesign d, {required ExposureSection? section}) {
  final double? m = _serviceMomentKnm(d);
  if (d.thickness <= 0 || d.barMm <= 0 || d.asPosShort <= 0) return null;
  return beamCrack(
    bMm: 1000,
    hMm: d.thickness,
    coverMm: d.coverMm,
    barDiaMm: d.barMm,
    barCount: _barsPerMetre(d.asPosShort, d.barMm),
    fcu: d.fcu,
    fy: d.fy,
    serviceMomentKnm: m,
    section: section,
  );
}

/// The rows a screen or the tab prints for one panel's crack check.
///
/// The same `Check` rows the beam prints, from the same card: a slab that took
/// its own path to a row would be the second wording of one clause.
List<Check> slabCrackChecks(
  TwoWayDesign design, {
  required ExposureSection? section,
  String elementId = '',
}) =>
    crackCardChecksOrRefusal(
      slabCrackResult(design, section: section),
      elementId: elementId,
      id: kSlabCrackRowId,
    );
