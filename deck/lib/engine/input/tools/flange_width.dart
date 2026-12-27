// The effective flange width of a T or L beam, as his workbook builds it.
//
// ECP 203 cl 6-3-1-8, heading «العرض الفعال لشفة القطاعات على شكل حرف T أو L»,
// printed on pp.6-38 and 6-39 (footers «صفحة رقم: ٣٨-٦» and «٣٩-٦»), read at
// 900 and 1200 dpi with the footer on the same page.
//
// It is one clause for both shapes, not a clause each. Its two equations print
// the T limit and the L limit side by side on the same line:
//   Eq [6-27a] p.6-38: T (16 t_s + b), L (L2/5 + b)
//   Eq [6-27b] p.6-39: T (6 t_s + b),  L (L2/10 + b)
// The T section's flange runs out on both sides of the web and takes the first
// limit of each equation; the L section's runs out on one side only and takes
// the second, which is tighter on both terms. This file used the T limits for
// both shapes, which overstates b_e on every edge beam and weakens the check
// the width is printed against.
//
// The page prints three more things with Eq [6-27b], all on p.6-39:
//   * L2 is estimated at 0.70 of the effective span for a beam continuous at
//     both ends, 0.80 for one continuous at one end.
//   * «ولا يزيد العرض الفعال لشفة القطاع على عرض الجذع b مضافاً إليه نصف
//     المسافة بين الكمرتين المجاورتين من الجانبين» - the third limit,
//     b + s/2, with s the distance between the two adjacent beams.
//   * «وفي حالة مشاركة الأسقف الخرسانية المتصلة بالكمرات في مقاومة قوى القص
//     التي تتعرض لها الكمرات يجب ألا يقل سمك البلاطة عن ٨٠ مم» - the slab
//     thickness floor, and it is conditional: it applies where the connected
//     slab shares in resisting the shear on the beams. It is checked here and
//     named on the row, never used to drop a flange without saying so.
//
// T: b_e = MIN(b + L2/5, b + 16 ts, b + s/2).
// L: b_e = MIN(b + L2/10, b + 6 ts, b + s/2).
// L2 is chosen by how the span ends: 0.70 L both ends continuous, 0.80 L one end
// continuous, L simply supported.
//
// The L shape was cited in this file as 6-3-1-9, and the whole rule at
// «p 6-42». Neither is printed: 6-3-1-9 is «شروط عامة» for a T or L beam and
// prints no flange width, and there is no page 6-42 for this rule. The numbers
// here were right; the address was wrong, and a wrong address sends a reader to
// a clause that says something else.
//
// Nothing here is a table. Every term is computed from the three inputs, and the
// term that governs is named, so a sheet can print which one decided b_e.

import 'dart:math' as math;

/// How the span ends, which picks the L2 factor.
enum FlangeEnds {
  /// 0.70 L
  bothContinuous,

  /// 0.80 L
  oneContinuous,

  /// L
  simplySupported,
}

/// The clause this rule comes from, printed on any sheet that uses it.
const String flangeClause =
    'ECP 203 cl 6-3-1-8, printed pp.6-38 and 6-39, Eqs 6-27-a and 6-27-b';

/// The L shape's limit, printed inside the same clause: Eq 6-27-b, p.6-39.
const String flangeClauseL = 'ECP 203 cl 6-3-1-8, Eq 6-27-b (printed p.6-39)';

/// A sloped flange is given the L section's limits. The page names T and L
/// only and prints nothing for a slope, so this is this file's conservative
/// reading, not a printed rule: 6 ts and L2/10, never the T's 16 ts and L2/5.
const String flangeClauseSloped =
    'ECP 203 cl 6-3-1-8, Eq 6-27-b, p.6-39 (sloped flange: the L limits, '
    'this file\'s conservative reading)';

/// Which side of the web the flange runs out on, which picks the clause.
enum FlangeSection {
  /// Flange both sides: cl 6-3-1-8, 16 ts and L2/5.
  t,

  /// Flange one side: cl 6-3-1-8 Eq 6-27-b, 6 ts and L2/10.
  l,

  /// A flange with a slope. The page names T and L only and prints nothing
  /// for a slope, so this takes the L section's limits, 6 ts and L2/10: the
  /// safe reading, the tighter of the two, and the section is never assumed to
  /// be a T.
  sloped,
}

/// What the flange width rule produced, and which term governed it.
class FlangeWidth {
  const FlangeWidth({
    required this.beMm,
    required this.l2Mm,
    required this.spanTermMm,
    required this.slabTermMm,
    required this.spacingTermMm,
    required this.governing,
    required this.tsOk,
    required this.section,
    this.review,
  });

  /// b_e, the effective flange width.
  final double beMm;

  /// L2, after the three-case selector.
  final double l2Mm;

  final double spanTermMm;
  final double slabTermMm;
  final double spacingTermMm;

  /// Which of the three terms is the smallest: 'L2/5', '16 ts' or 's/2' for a
  /// T section, 'L2/10', '6 ts' or 's/2' for an L.
  final String governing;

  /// The shape the width was computed for, so a sheet can print the clause that
  /// actually governs it instead of the T clause on both.
  final FlangeSection section;

  /// The clause this width came from.
  String get clause =>
      section == FlangeSection.l ? flangeClauseL : flangeClause;

  /// The slab floor of cl 6-3-1-8 p.6-39: ts >= 80 mm where the connected
  /// slab shares in resisting the shear on the beams. Checked, not assumed.
  final bool tsOk;

  /// Set when the rule cannot be applied at all, in words that name the input.
  final String? review;
}

/// The three-case selector for L2, on its own so a test can hold each case.
double l2For(double spanMm, FlangeEnds ends) =>
    spanMm *
    switch (ends) {
      FlangeEnds.bothContinuous => 0.70,
      FlangeEnds.oneContinuous => 0.80,
      FlangeEnds.simplySupported => 1.0,
    };

/// The effective flange width. A missing or non-positive input comes back as a
/// review naming it; nothing is filled in.
FlangeWidth flangeWidthBe({
  required double webWidthMm,
  required double spanMm,
  required double slabThicknessMm,
  required double spacingMm,
  required FlangeEnds ends,
  FlangeSection section = FlangeSection.t,
}) {
  if (webWidthMm <= 0) {
    return FlangeWidth(
      beMm: 0,
      l2Mm: 0,
      spanTermMm: 0,
      slabTermMm: 0,
      spacingTermMm: 0,
      governing: '-',
      tsOk: false,
      section: section,
      review: 'REVIEW: web width b not held',
    );
  }
  if (spanMm <= 0) {
    return FlangeWidth(
      beMm: 0,
      l2Mm: 0,
      spanTermMm: 0,
      slabTermMm: 0,
      spacingTermMm: 0,
      governing: '-',
      tsOk: false,
      section: section,
      review: 'REVIEW: span not held',
    );
  }
  if (slabThicknessMm <= 0) {
    return FlangeWidth(
      beMm: 0,
      l2Mm: 0,
      spanTermMm: 0,
      slabTermMm: 0,
      spacingTermMm: 0,
      governing: '-',
      tsOk: false,
      section: section,
      review: 'REVIEW: slab thickness ts not held',
    );
  }
  if (spacingMm <= 0) {
    return FlangeWidth(
      beMm: 0,
      l2Mm: 0,
      spanTermMm: 0,
      slabTermMm: 0,
      spacingTermMm: 0,
      governing: '-',
      tsOk: false,
      section: section,
      review: 'REVIEW: spacing input not held',
    );
  }

  final l2 = l2For(spanMm, ends);
  // The L section's flange runs out on one side only, so both of its limits
  // are tighter than the T's: Eq 6-27-b gives L2/10 instead of L2/5 (half)
  // and 6 ts instead of 16 ts.
  final isL = section != FlangeSection.t;
  final spanTerm = webWidthMm + l2 / (isL ? 10 : 5);
  final slabTerm = webWidthMm + (isL ? 6 : 16) * slabThicknessMm;
  final spacingTerm = webWidthMm + spacingMm / 2;
  final be = math.min(spanTerm, math.min(slabTerm, spacingTerm));
  final spanLabel = isL ? 'L2/10' : 'L2/5';
  final slabLabel = isL ? '6 ts' : '16 ts';
  final governing = be == spanTerm
      ? spanLabel
      : (be == slabTerm ? slabLabel : 's/2');

  return FlangeWidth(
    beMm: be,
    l2Mm: l2,
    spanTermMm: spanTerm,
    slabTermMm: slabTerm,
    spacingTermMm: spacingTerm,
    governing: governing,
    section: section,
    tsOk: slabThicknessMm >= 80,
    review: slabThicknessMm >= 80
        ? null
        : 'REVIEW: ts ${slabThicknessMm.toStringAsFixed(0)} mm is under the '
            '80 mm of cl 6-3-1-8 p.6-39, which applies where the connected '
            'slab shares in the beam shear',
  );
}
