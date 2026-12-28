// ---------------------------------------------------------------------------
// بند ٣، ص.٦-٧، من 6-2-1-2-3 «التسليح»:
//
//   «في البلاطات المستمرة التي تتساوى أو تتقارب فيها أطوال البحور بفارق لا يزيد
//    على ٢٠٪ من البحر الأكبر، وتحت ظروف التحميل العادية يمكن أن يكمش نصف التسليح
//    الرئيسي عند خمس البحر الخالص من وجه الركائز التي تستمر فوقها البلاطة ويتمتد
//    في البحر المجاور إلى مسافة تساوي ربع أكبر البحر إذا لم تكن الأسياخ قد رتبت
//    تبعاً لمنحنى عزوم الانحناء.»
//
// Read at 400 dpi from PDF 198; the footer prints ٦-٧ and that page's offset is
// +191, so the printed page is 6-7.
//
// Three conditions, all of them, and then a permission - not a requirement:
//
//   1. the spans are equal or within 20 % of the largest;
//   2. ordinary loading conditions;
//   3. the bars were NOT arranged on the moment curve.
//
// The third is the one that is easy to drop, and dropping it turns a permission
// into an instruction to cut. Where the bars follow the moment curve - which is
// how this app arranges them, top strips over the supports and bottom bars at
// mid-span - the permission does not arise at all and every bar runs its full
// length. Cutting half the steel at a fifth of the span is what the clause
// allows when the bars do NOT follow the curve; it is not what it asks for.
// ---------------------------------------------------------------------------

/// The share of the main steel بند ٣ allows to be curtailed: half of it.
const double kSlabCurtailmentShare = 0.5;

/// The difference in span length, as a share of the larger span, above which
/// the clause stops applying: 20 %.
const double kSlabCurtailmentSpanTolerance = 0.20;

/// Whether two adjacent spans are close enough for بند ٣: a difference of not
/// more than 20 % of the larger span.
bool slabSpansWithinCurtailmentTolerance({
  required double spanMm,
  required double adjacentSpanMm,
}) {
  if (spanMm <= 0 || adjacentSpanMm <= 0) {
    throw ArgumentError('a span is a positive length');
  }
  final double larger = spanMm > adjacentSpanMm ? spanMm : adjacentSpanMm;
  return (spanMm - adjacentSpanMm).abs() <=
      kSlabCurtailmentSpanTolerance * larger + 1e-9;
}

/// بند ٣'s decision for one support line, with the two lengths it names.
class SlabCurtailmentRule {
  const SlabCurtailmentRule({
    required this.spansWithinTolerance,
    required this.ordinaryLoading,
    required this.barsFollowMomentCurve,
    required this.clearSpanMm,
    required this.largerSpanMm,
  });

  /// Condition 1: the adjacent spans are equal or within 20 % of the larger.
  /// Null where this engine does not know them - it designs one panel, not the
  /// line of panels a support carries - and an unknown condition is not a pass.
  final bool? spansWithinTolerance;

  /// Condition 2: ordinary loading conditions.
  final bool ordinaryLoading;

  /// Condition 3: the bars were arranged on the moment curve. When true the
  /// permission does not arise, whatever the other two say.
  final bool barsFollowMomentCurve;

  /// The clear span the cut is measured from, mm.
  final double clearSpanMm;

  /// The larger of the two adjacent spans, mm, which the extension is a
  /// quarter of.
  final double largerSpanMm;

  /// True only when all three conditions hold.
  bool get permitted =>
      spansWithinTolerance == true &&
      ordinaryLoading &&
      !barsFollowMomentCurve;

  /// Where half the main steel is bent up, measured from the face of the
  /// support the slab runs over: a fifth of the clear span.
  ///
  /// Read at 400 dpi from PDF 198 (printed 6-7), item 3: «يمكن أن يكسب نصف
  /// التسليح الرئيسي عند خمس البحر الخالص من وجه الركائز» - «يكسب» is bent up,
  /// not cut off. The bar carries on over the support and into the adjacent
  /// span, which is why the length it takes is longer than a straight bar and
  /// the economy it buys is in the top steel it replaces, not in its own
  /// length.
  double get cutPointMm => clearSpanMm / 5;

  /// How far the cut bars run on into the adjacent span: a quarter of the
  /// larger span.
  double get extensionMm => largerSpanMm / 4;

  /// The line the report prints. It says which condition decided, because a
  /// bare "permitted" hides the one that usually decides it.
  String get lineEn {
    if (permitted) {
      return 'item 3 (p.6-7): permitted - half the main steel may be bent up at '
          '${_f(cutPointMm)} mm from the support face and run '
          '${_f(extensionMm)} mm into the adjacent span';
    }
    final String why = spansWithinTolerance == null
        ? 'the adjacent spans are not known to this engine'
        : spansWithinTolerance == false
            ? 'the spans differ by more than 20 % of the larger'
            : !ordinaryLoading
            ? 'the loading is not ordinary'
            : 'the bars are arranged on the moment curve';
    return 'item 3 (p.6-7): not permitted - $why, so no bar is bent up';
  }

  static String _f(double v) => v.toStringAsFixed(0);
}

/// بند ٣ for one support line. A non-positive span throws: the lengths below
/// are a fifth and a quarter of numbers that have to mean something.
SlabCurtailmentRule slabCurtailmentRule({
  required double clearSpanMm,
  required double largerSpanMm,
  required bool? spansWithinTolerance,
  required bool ordinaryLoading,
  required bool barsFollowMomentCurve,
}) {
  if (clearSpanMm <= 0 || largerSpanMm <= 0) {
    throw ArgumentError('a span is a positive length');
  }
  return SlabCurtailmentRule(
    spansWithinTolerance: spansWithinTolerance,
    ordinaryLoading: ordinaryLoading,
    barsFollowMomentCurve: barsFollowMomentCurve,
    clearSpanMm: clearSpanMm,
    largerSpanMm: largerSpanMm,
  );
}
