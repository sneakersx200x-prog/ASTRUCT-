// The shrinkage and temperature steel, as a row of its own.
//
// It was buried inside "the minimum steel" everywhere it was applied, which is
// the one place a check must not hide: a reader who sees a minimum-steel row
// that passes cannot tell whether the shrinkage bars were counted at all, and
// the element that never applied them reads exactly like the one that did.
//
// Each element has its own clause, and they are not interchangeable:
//
//   6-7-4-3, p.6-75/76  the slabs cast on the ground, 0.25 % for mild steel,
//                       0.15 % at f_cu <= 30, 0.18 % at f_cu >= 40, linear
//                       between them, and never fewer than five 10 mm bars per
//                       metre each way - and 6-7-4-4 on the same page, which
//                       puts a floor of 0.3 f_ctr/f_y under the reinforced slab
//                       on grade, Eq [6-61-b];
//   6-2-1-2-6           the same ratios for a suspended slab - the same
//                       numbers, a different element;
//   6-7-1 item 3, p.6-69  the footings, 0.10 % of the gross section.
//
// An element none of them reaches gets a row that says so and why, not a gap:
// an element missing from a table reads as one that passed.
import 'package:astruct/l10n/l10n.dart';
import '../../../report/doc_l10n.dart';

import '../../input/tools/concrete_strength.dart' show fctrNmm2;
import '../../results/check.dart';
import '../../results/source_ref.dart';

/// The area of five 10 mm bars over one metre: the floor 6-7-4-3 puts under the
/// ratio, in mm2 per metre of width. 78.54 mm2 a bar, five of them.
const double kFiveBars10PerMetreMm2 = 5 * 78.53981633974483;

/// The ratio 6-7-4-3 asks for, as a fraction of the gross section.
///
/// Mild steel is a different row of the table and not a different grade of
/// concrete: 0.25 % whatever f_cu is. Between 30 and 40 the clause moves
/// linearly, so 35 asks 0.165 %.
double shrinkageRatio({required double fcu, bool mildSteel = false}) {
  if (mildSteel) return 0.0025;
  if (fcu <= 30) return 0.0015;
  if (fcu >= 40) return 0.0018;
  return 0.0015 + (fcu - 30) / 10 * 0.0003;
}

/// The clause a slab's row cites, and the page it is on.
enum SlabShrinkage {
  /// A slab cast on the ground: 6-7-4-3, p.6-75/76, and 6-7-4-4 on the same
  /// page for the reinforced slab's own floor of 0.3 f_ctr/f_y, Eq [6-61-b].
  ///
  /// Read on the page on 29 Dec 2026: 6-7-4-4 prints «ولا تقل نسبة صلب
  /// التسليح في هذه البلاطات عن» followed by mu = 0.3 f_ctr/f_y, with mu not
  /// under 0.25 % for mild steel, 0.15 % at f_cu <= 30 and 0.18 % at f_cu >= 40
  /// between them, and not fewer than five 10 mm bars a metre each way. The
  /// ratio is the greater of the limbs, which is what this row takes.
  onGround(
    '6-7-4-3 and 6-7-4-4',
    '6-75/76',
    'a slab cast on the ground',
    hasPointThreeFctrOverFy: true,
  ),

  /// A suspended slab: 6-2-1-2-6, p.6-6.
  ///
  /// Read off the printed page: the ratio is the greater of 0.6/f_y of the
  /// gross section and 0.15 % of it at f_cu <= 30 (0.18 % at f_cu >= 40, and
  /// 0.25 % for mild steel). The clause prints no five-bars-a-metre floor -
  /// that is 6-7-4-3's, and 6-7-4-3 is the slab cast on the ground.
  suspended(
    '6-2-1-2-6',
    '6-6',
    'a suspended slab',
    hasFiveBarFloor: false,
    hasPointSixOverFy: true,
  );

  const SlabShrinkage(
    this.clause,
    this.page,
    this.what, {
    this.hasFiveBarFloor = true,
    this.hasPointSixOverFy = false,
    this.hasPointThreeFctrOverFy = false,
  });

  final String clause;
  final String page;
  final String what;

  /// Whether the clause carries 6-7-4-3's floor of five 10 mm bars a metre.
  /// It is that clause's, and it is not borrowed: a floor from another clause
  /// either hides a shortfall or invents one.
  final bool hasFiveBarFloor;

  /// Whether the clause carries the 0.6/f_y limb of 6-2-1-2-6.
  final bool hasPointSixOverFy;

  /// Whether the clause carries 6-7-4-4's floor of 0.3 f_ctr/f_y, Eq [6-61-b].
  final bool hasPointThreeFctrOverFy;
}

/// The steel a design places against the shrinkage clause, or the named reason
/// it places none.
///
/// A bare `null` was the old shape and it could not tell "this design places no
/// separate shrinkage mesh" from "the caller forgot to pass the area": the row
/// printed the same sentence for both, and the second is a defect nobody would
/// ever see. There is no null case here. The caller states which of the two it
/// holds, and an unplaced area has to name its reason in the design's words.
class PlacedSteel {
  /// The area the design places in the direction the clause is about.
  const PlacedSteel.area(double this.mm2PerMetre) : whyKey = null;

  /// No area, and the reason why, as a template key with no slots.
  const PlacedSteel.none(String this.whyKey) : mm2PerMetre = null;

  final double? mm2PerMetre;

  /// Why no area is held. Null when [mm2PerMetre] is set.
  final String? whyKey;

  bool get isPlaced => mm2PerMetre != null;
}

/// The slab's shrinkage row: the steel placed against the ratio and the floor.
///
/// [placed] is what the design places in the weaker direction - the one the
/// clause is about - or the named reason it places none; [thicknessMm] is the
/// gross depth the ratio is taken on. A null thickness is NOT COMPUTED with the
/// reason, never a pass.
/// The sentence that names the requirement, as a key with two slots: the
/// element, and the limbs the clause takes the greater of.
const String kRequirementNote =
    'the requirement for {0} is the greater of {1}';

/// Why the row is a dash rather than a verdict.
///
/// The comparison this clause needs is the steel extended in the direction at
/// the section, and the moment steel only covers the minimum where it runs: a
/// bottom bar that stops at a cut-off point does not cover the rest of the
/// span. This design names a bar per direction at its worst section and holds
/// no start and end for it, so the area at a section is not a number the app
/// can read - and a dash is truer than a pass built on the panel's largest
/// area, which would turn a slab reinforced at mid-span only into a green row.
const String kNoExtentNote =
    'the comparison needs the steel extended in this direction at the section, '
    'and this design names a bar per direction without where each one starts '
    'and ends, so the row stays a dash rather than a pass built on the '
    'panel\'s largest area';

Check slabShrinkageCheck({
  required String elementId,
  required SlabShrinkage which,
  required double? fcu,
  required double? thicknessMm,
  required PlacedSteel placed,
  required double? fy,
  bool mildSteel = false,
}) {
  final SourceRef source = SourceRef.code(
    which.clause,
    page: which.page,
  );
  if (fcu == null || thicknessMm == null) {
    return Check(
      id: 'shrinkage',
      elementId: elementId,
      nameKey: 'Shrinkage and temperature steel',
      verdict: CheckVerdict.notComputed,
      source: source,
      noteEn: enf(
        'the grade or the thickness is not held, so the clause asks for an '
        'area this app cannot work out',
        const <String>[],
      ),
      noteAr: arf(
        'the grade or the thickness is not held, so the clause asks for an '
        'area this app cannot work out',
        const <String>[],
      ),
      atMost: false,
    );
  }
  final double ratio = shrinkageRatio(fcu: fcu, mildSteel: mildSteel);
  final double gross = thicknessMm * 1000; // mm2 per metre of width
  double required = ratio * gross;
  const String kRatioLimb =
      '{0} per cent of the gross section, {1} mm2 a metre';
  final List<String> limbArgs = <String>[
    (ratio * 100).toStringAsFixed(2),
    (ratio * gross).toStringAsFixed(0),
  ];
  final List<String> limbs = <String>[enf(kRatioLimb, limbArgs)];
  final List<String> limbsAr = <String>[arf(kRatioLimb, limbArgs)];
  if (which.hasPointSixOverFy) {
    if (fy == null || fy <= 0) {
      return Check(
        id: 'shrinkage',
        elementId: elementId,
        nameKey: 'Shrinkage and temperature steel',
        verdict: CheckVerdict.notComputed,
        source: source,
        noteEn: enf(
          'the clause asks for 0.6/f_y of the gross section and the steel grade '
          'is not held',
          const <String>[],
        ),
        noteAr: arf(
          'the clause asks for 0.6/f_y of the gross section and the steel grade '
          'is not held',
          const <String>[],
        ),
        atMost: false,
      );
    }
    final double fromFy = 0.6 / fy * gross;
    if (fromFy > required) required = fromFy;
    const String kFyLimb = '0.6/f_y of it, {0} mm2 a metre';
    limbs.add(enf(kFyLimb, <String>[fromFy.toStringAsFixed(0)]));
    limbsAr.add(arf(kFyLimb, <String>[fromFy.toStringAsFixed(0)]));
  }
  // 6-7-4-4, Eq [6-61-b] on p.6-76: the reinforced slab on grade carries at
  // least 0.3 f_ctr/f_y. Without it the row asked 0.15 per cent of a 140 mm
  // slab - 210 mm2 a metre - where the code asks 329 on the same section.
  if (which.hasPointThreeFctrOverFy) {
    if (fy == null || fy <= 0) {
      return Check(
        id: 'shrinkage',
        elementId: elementId,
        nameKey: 'Shrinkage and temperature steel',
        verdict: CheckVerdict.notComputed,
        source: source,
        noteEn: enf(
          'Eq [6-61-b] asks for 0.3 f_ctr/f_y and the steel grade is not held',
          const <String>[],
        ),
        noteAr: arf(
          'Eq [6-61-b] asks for 0.3 f_ctr/f_y and the steel grade is not held',
          const <String>[],
        ),
        atMost: false,
      );
    }
    final double fctr = fctrNmm2(fcu: fcu, fy: fy);
    final double fromFctr = 0.3 * fctr / fy * gross;
    if (fromFctr > required) required = fromFctr;
    const String kFctrLimb =
        '0.3 f_ctr/f_y of it, Eq [6-61-b] on p.6-76, {0} mm2 a metre';
    limbs.add(enf(kFctrLimb, <String>[fromFctr.toStringAsFixed(0)]));
    limbsAr.add(arf(kFctrLimb, <String>[fromFctr.toStringAsFixed(0)]));
  }
  if (which.hasFiveBarFloor && kFiveBars10PerMetreMm2 > required) {
    required = kFiveBars10PerMetreMm2;
    const String kFiveBarLimb =
        'never fewer than five 10 mm bars a metre, {0} mm2';
    limbs.add(enf(kFiveBarLimb, <String>[kFiveBars10PerMetreMm2.toStringAsFixed(0)]));
    limbsAr.add(arf(kFiveBarLimb, <String>[kFiveBars10PerMetreMm2.toStringAsFixed(0)]));
  }
  // The requirement is known and the placed steel is not: the row carries the
  // number the clause asks for and says, in the design's own words, why nothing
  // was placed against it. Two dashes would hide the requirement, which is the
  // one number the reader came for - and it is the app's gap, not his.
  final double? providedMm2PerMetre = placed.mm2PerMetre;
  return Check(
    id: 'shrinkage',
    elementId: elementId,
    nameKey: 'Shrinkage and temperature steel',
    value: providedMm2PerMetre,
    limit: required,
    unit: 'mm2/m',
    verdict: providedMm2PerMetre == null
        ? CheckVerdict.notComputed
        : verdictAgainst(
            value: providedMm2PerMetre,
            limit: required,
            atMost: false,
          ),
    source: source,
    atMost: false,
    noteEn: enf(kRequirementNote, <String>[
      which.what,
      limbs.join(', and '),
    ]) +
        (placed.whyKey == null
            ? ''
            : ' ${enf(placed.whyKey!, const <String>[])}'),
    noteAr: arf(kRequirementNote, <String>[
      arf(which.what, const <String>[]),
      limbsAr.join(' ${arf('and', const <String>[])} '),
    ]) +
        (placed.whyKey == null
            ? ''
            : ' ${arf(placed.whyKey!, const <String>[])}'),
  );
}

/// The footing's shrinkage row: 6-7-1 item 3, p.6-69, 0.10 % of the gross
/// section.
Check footingShrinkageCheck({
  required String elementId,
  required double? providedMm2PerMetre,
  required double? thicknessMm,
  double? mainSteelMm2PerMetre,
}) {
  const SourceRef source = SourceRef.code('6-7-1 item 3', page: '6-69');
  if (thicknessMm == null || providedMm2PerMetre == null) {
    return Check(
      id: 'shrinkage',
      elementId: elementId,
      nameKey: 'Shrinkage and temperature steel',
      verdict: CheckVerdict.notComputed,
      source: source,
      noteEn: 'the depth or the placed steel is not held',
      atMost: false,
    );
  }
  // Item 3 is two limbs, and the row takes the greater: 0.10 per cent of the
  // gross section, and not less than 20 per cent of the main steel. Applying
  // only the first hides a footing whose main steel is heavy enough to ask for
  // more shrinkage steel than the ratio does.
  double required = 0.001 * thicknessMm * 1000;
  // The limbs are keys with their numbers in the slots, and each has an Arabic
  // side, because the row prints them inside a sentence the page reads. They
  // were English strings joined by hand, so an Arabic page read the whole
  // requirement in English - and the sentence differed only by the two numbers,
  // which is one sentence with slots and not six sentences.
  const String kRatioLimb =
      '{0} per cent of the gross section, {1} mm2 a metre';
  const String kMainSteelLimb =
      '{0} per cent of the main steel, {1} mm2 a metre';
  final List<String> limbs = <String>[
    enf(kRatioLimb, <String>['0.10', required.toStringAsFixed(0)]),
  ];
  final List<String> limbsAr = <String>[
    arf(kRatioLimb, <String>['0.10', required.toStringAsFixed(0)]),
  ];
  if (mainSteelMm2PerMetre != null) {
    final double fromMain = 0.2 * mainSteelMm2PerMetre;
    limbs.add(enf(kMainSteelLimb, <String>['20', fromMain.toStringAsFixed(0)]));
    limbsAr.add(arf(kMainSteelLimb, <String>['20', fromMain.toStringAsFixed(0)]));
    if (fromMain > required) required = fromMain;
  }
  return Check(
    id: 'shrinkage',
    elementId: elementId,
    nameKey: 'Shrinkage and temperature steel',
    value: providedMm2PerMetre,
    limit: required,
    unit: 'mm2/m',
    verdict: verdictAgainst(
      value: providedMm2PerMetre,
      limit: required,
      atMost: false,
    ),
    source: source,
    atMost: false,
    noteKey: 'the requirement is the greater of {0}',
    noteArgs: <String>[
      // The list's separator is a word of the page's language like any other,
      // so it comes from the dictionary instead of being typed here.
      (isArabic ? limbsAr : limbs).join(docTr(isArabic ? 'ar' : 'en', ', and ')),
    ],
  );
}

/// The bars that place a required area at the widest spacing the slab allows.
///
/// The diameter is not chosen: it falls out. The clause asks for an area per
/// metre, the spacing has a ceiling, and the smallest standard bar that meets
/// the area at that ceiling is the answer - 210 mm2 a metre at 200 mm is one
/// 8 mm bar every 200 mm (251 mm2), and nothing larger.
///
/// Returns null when even the largest bar at that spacing falls short, which is
/// the one case where the caller has to do something other than print a bar.
({double diaMm, double spacingMm, double areaMm2})? shrinkageBarFor({
  required double requiredMm2PerMetre,
  double maxSpacingMm = 200,
  List<double> standardMm = const <double>[8, 10, 12, 14, 16, 20],
}) {
  for (final double dia in standardMm) {
    final double bar = 3.141592653589793 * dia * dia / 4;
    // The spacing that gives the required area with this bar, floored to the
    // 5 mm the drawings use, and never above the ceiling.
    final double spacing = bar * 1000 / requiredMm2PerMetre;
    if (spacing >= maxSpacingMm) {
      final double used = maxSpacingMm;
      return (
        diaMm: dia,
        spacingMm: used,
        areaMm2: bar * 1000 / used,
      );
    }
  }
  return null;
}

/// The mesh a slab panel is given, decided once.
///
/// The drawing, the bar table and the check row all read this one answer: the
/// requirement comes from [slabShrinkageCheck] on the panel's own thickness and
/// grade, the bar is [shrinkageBarFor] at the spacing ceiling, and the area is
/// that bar's. Two callers working the mesh out separately is how a drawing
/// shows Ø8@200 while the check row reports that nothing was placed - which is
/// what the board printed: `not computed`, a dash, and a mesh on the plate.
///
/// Null when the clause cannot be read at all - no grade, no thickness - or
/// when even the largest standard bar at the ceiling falls short of the
/// requirement. Both are the caller's to name, and neither is a mesh.
({
  double diaMm,
  double spacingMm,
  double areaMm2,
  double requiredMm2PerMetre,
})? slabShrinkageMesh({
  required SlabShrinkage which,
  required double? fcu,
  required double? fy,
  required double? thicknessMm,
  bool mildSteel = false,
}) {
  final Check row = slabShrinkageCheck(
    elementId: '',
    which: which,
    fcu: fcu,
    thicknessMm: thicknessMm,
    placed: const PlacedSteel.none(''),
    fy: fy,
    mildSteel: mildSteel,
  );
  final double? required = row.limit;
  if (required == null || required <= 0) return null;
  final ({double diaMm, double spacingMm, double areaMm2})? bar =
      shrinkageBarFor(requiredMm2PerMetre: required);
  if (bar == null) return null;
  return (
    diaMm: bar.diaMm,
    spacingMm: bar.spacingMm,
    areaMm2: bar.areaMm2,
    requiredMm2PerMetre: required,
  );
}

/// A row for an element none of these clauses reaches.
///
/// NOT APPLICABLE with the reason, not an absent row: an element missing from a
/// table reads as one that passed, and "the shrinkage steel was not asked for"
/// and "it was asked for and provided" must never look the same.
Check shrinkageNotApplicable({
  required String elementId,
  required String why,
}) => Check(
  id: 'shrinkage',
  elementId: elementId,
  nameKey: 'Shrinkage and temperature steel',
  verdict: CheckVerdict.notApplicable,
  source: SourceRef.method(why),
  noteEn: why,
);
