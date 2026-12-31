// The gap a bar has to keep, from the code's own rule.
//
// cl. 7-3-3-1, printed p.7-6, figure (7-2). The rule is one rule and it has
// readers on both sides - the bar schedule, the clear spacing check, the
// ribbed slab and the pile cap - so it lives here with the other tools rather
// than inside the aggregate design, which made those inputs import a design to
// ask a question about a bar. This file is the rule; `aggregate_engine.dart` is
// one of its callers and not where it is written.
import 'dart:math' as math;

/// A length in millimetres: whole when it is whole, one decimal otherwise.
/// The same spelling the aggregate design prints with; it is one line and it
/// stays with the rule that needs it rather than crossing a layer for it.
/// A requirement is stated to a tenth of a millimetre, rounded up: a gap the
/// code asks for is a gap the steel has to clear.
double _ceilRequirement(double mm) => (mm * 10).ceilToDouble() / 10;

/// Isolates a run so the bidi algorithm cannot move it inside the sentence.
String _iso(String s) => '\u2068$s\u2069';

String _mm(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// The clause's one number: the clear gap is at least this much times the
/// nominal maximum aggregate.
///
/// Its two directions are one statement. A gap of 1.5 D is a maximum size of D
/// against a gap of D / 1.5, so the aggregate design's "two thirds of the clear
/// spacing" limit reads the factor from here instead of writing 2/3 beside a
/// 1.5 that lives somewhere else, and the two cannot drift apart on one design.
const double kAggregateSpacingFactor = 1.5;

class SpacingRequirement {
  const SpacingRequirement({
    required this.requiredMm,
    required this.byBarMm,
    required this.byAggregateMm,
    required this.byBundleMm,
    required this.betweenRowsMm,
    required this.governing,
    required this.review,
    required this.note,
  });

  final double requiredMm;
  final double byBarMm;
  final double byAggregateMm;
  final double byBundleMm;

  /// The gap between one row of bundles and the next - b of the same figure.
  /// Zero for single bars, where there is no row of bundles to measure to.
  final double betweenRowsMm;

  /// Which term governs: the bar, the aggregate, or the bundle's own term.
  final String governing;

  /// True where a term could not be computed, so the answer is not a verdict.
  final bool review;
  final String note;

  static const String clause = '7-3-3-1';

  /// The printed page is the reference; the PDF page goes beside it.
  static const String page = 'p.7-6';
}

SpacingRequirement spacingRequirement({
  required double barDiaMm,
  required double nominalMaxAggMm,
  bool bundle = false,
  double bundleEquivalentMm = 0,
}) {
  final byBar = barDiaMm;
  final byAgg = kAggregateSpacingFactor * nominalMaxAggMm;
  // A bundle has TWO printed gaps, not one, and the direction is what tells
  // them apart: figure (7-2) under cl. 7-3-3-1, printed p.7-6, puts a between
  // two bundles along the row and b between one row of bundles and the next.
  //   a = the greater of the bundle's equivalent diameter phi-e, 1.5 x the
  //       nominal maximum aggregate, and the nominal maximum aggregate + 15 mm.
  //       phi-e is defined in cl. 4-2-5-1 item و, printed p.4-50 «طول التماسك»;
  //       the page prints that reference's letter last (4-2-5-1-f) while a
  //       clause heading prints it first (1-3-3-7), and both are one rule: the
  //       letter is a level, and where it sits on the line is the page's
  //       typography and not the number.
  //   b = the greater of the largest single bar's diameter, phi-e, and 1.5 x
  //       the nominal maximum aggregate.
  // The +15 mm is on the AGGREGATE, never on a bar diameter, and the bar
  // diameter is not one of a's terms at all - it is b's. This function used to
  // take the largest of both gaps and the bar diameter as one number, which is
  // conservative and is not the rule the page prints: for a bundle of 32 mm
  // bars at a 10 mm aggregate it asked for 32 mm along the row where the page
  // asks for max(phi-e, 15, 25) = 25.
  final byBundle = bundle
      ? math.max(bundleEquivalentMm, nominalMaxAggMm + 15)
      : 0.0;
  final betweenRows = bundle
      ? math.max(byBar, math.max(bundleEquivalentMm, byAgg))
      : 0.0;
  // The in-row check is a. b is carried for the row-to-row check and printed
  // with it, because a bundle that passes along the row can still be too tight
  // between rows.
  final terms = bundle ? <double>[byAgg, byBundle] : <double>[byBar, byAgg];
  final required = terms.reduce(math.max);

  final String governing;
  if (bundle && byBundle >= required - 1e-9) {
    governing = bundleEquivalentMm > 0 && bundleEquivalentMm >= required - 1e-9
        ? 'القطر المكافئ للحزمة'
        : 'حد الحزمة (المقاس + 15 مم)';
  } else if (byAgg >= required - 1e-9) {
    governing =
        'مقاس الركام (مرة ونصف ${_mm(nominalMaxAggMm)} = ${_mm(byAgg)})';
  } else {
    governing = 'قطر السيخ (${_mm(byBar)})';
  }

  final review = bundle && bundleEquivalentMm <= 0;
  // One sentence, with every number isolated, and no stray symbol standing on
  // its own: a bare «ب =» beside Arabic and digits is exactly the shape that
  // came back reordered on the screen. The requirement is said in words.
  final note = review
      ? 'الحزمة: القطر المكافئ غير مدخل، فالمطلوب ${_iso(_mm(required))} من الشرطين '
            'المعلومين فقط، والحكم مراجعة حتى يتقرأ.'
      : bundle
      ? 'الحزمة: المطلوب أكبر من القطر المكافئ ${_iso(_mm(bundleEquivalentMm))}، ومن '
            '${_iso('1٫5')} × المقاس ${_iso(_mm(byAgg))}، ومن المقاس زائد ${_iso('15')} '
            'مم. الحاكم ${_iso(_mm(required))} مم.'
      : 'السيخ المفرد: المطلوب أكبر من قطر السيخ ${_iso(_mm(byBar))}، ومن ${_iso('1٫5')} '
            '× المقاس ${_iso(_mm(byAgg))}. الحاكم ${_iso(_mm(required))} مم.';

  return SpacingRequirement(
    requiredMm: _ceilRequirement(required),
    byBarMm: byBar,
    byAggregateMm: byAgg,
    byBundleMm: byBundle,
    betweenRowsMm: betweenRows,
    governing: governing,
    review: review,
    note: note,
  );
}

/// The clause's answer, or null when the nominal maximum aggregate has not been
/// entered.
///
/// A missing aggregate is not a zero and it is not the bar. The clause has two
/// terms and one of them is unknown, so there is no requirement to report: the
/// caller names the field - `cover/aggregateSize`, on the cover screen - rather
/// than printing the bar's own diameter as though the clause had asked for it.
SpacingRequirement? spacingRequirementOrNull({
  required double barDiaMm,
  required double? nominalMaxAggMm,
  bool bundle = false,
  double bundleEquivalentMm = 0,
}) {
  final double? agg = nominalMaxAggMm;
  if (agg == null || agg.isNaN || agg <= 0) return null;
  return spacingRequirement(
    barDiaMm: barDiaMm,
    nominalMaxAggMm: agg,
    bundle: bundle,
    bundleEquivalentMm: bundleEquivalentMm,
  );
}
