// ---------------------------------------------------------------------------
// A concentrated load on a two-way solid slab: cl. 6-2-1-5-2, printed p.6-13.
//
// The page's own words for the two spans are "the two suspended spans, short
// and long" (البحران المعلقان). It does not define "suspended" numerically
// anywhere on the page - no sentence says "between the faces of the supports"
// and none says "to the centre of the support" - so this file takes the clear
// span, which is the convention the rest of the slab engine already uses, and
// says so on the row instead of letting the choice look like the page's.
//
// Which span is which is not left to the printed order: Eq [6-13a] gives a1
// the share P b1 / (a1 + b1), which is the larger share when b1 is the long
// span. So a1 is the short span because the arithmetic says so.
//
// What the page prints, and what this file computes from it:
//   b1/a1 <= 1.5                    the two-way distribution is allowed
//   P_a1 = P b1 / (a1 + b1)         Eq [6-13a]
//   P_b1 = P a1 / (a1 + b1)         Eq [6-13b]
//   S1 = t1 + 2c + t                figure (6-3), p.6-11: the contact dimension
//   S2 = t2 + 2c + t                spread through cover and slab at 45 degrees
//   width, short direction = S2 + 0.4 a1              Eq [6-14]
//   width, long direction  = S1 + 0.4 a1 (2 - a1/b1)  Eq [6-15]
//
// The extra moment is the load on a strip of that width: P_a1 over the span
// a1, divided by the width. The page prints the distribution and no moment
// equation of its own, so the span denominator is the panel's own - the same
// 8 / 10 / 12 the distributed load uses by its end continuity - and the row
// names it as the engine's statics rather than the page's formula.
// ---------------------------------------------------------------------------
library;

import 'dart:math' as math;

/// Why a concentrated load cannot be designed by this clause.
enum ConcentratedLoadRefusal {
  /// b1/a1 above 1.5: the clause turns the panel into a one-way panel.
  ratioAboveLimit,

  /// A line load: cl. 6-2-1-5-1, p.6-11, which is the one-way route.
  lineLoad,
}

/// One concentrated load, as the card enters it.
class SlabConcentratedLoadInput {
  const SlabConcentratedLoadInput({
    required this.pKnm,
    required this.t1Mm,
    required this.t2Mm,
    this.isLineLoad = false,
  });

  /// The load itself, kN.
  final double pKnm;

  /// The contact dimension in the long span's direction, mm (t1 in figure 6-3).
  final double t1Mm;

  /// The contact dimension in the short span's direction, mm (t2 in figure 6-3).
  final double t2Mm;

  /// A line load, such as a wall, is cl. 6-2-1-5-1 and not this clause.
  final bool isLineLoad;
}

/// The answer: either the printed numbers and the extra moments, or the refusal
/// with the number that caused it.
class SlabConcentratedLoadResult {
  const SlabConcentratedLoadResult({
    required this.refusal,
    required this.ratio,
    required this.pShortKnm,
    required this.pLongKnm,
    required this.s1Mm,
    required this.s2Mm,
    required this.widthShortMm,
    required this.widthLongMm,
    required this.extraShortKnmPerM,
    required this.extraLongKnmPerM,
    required this.spanDenominatorShort,
    required this.spanDenominatorLong,
    required this.totalShortKnmPerM,
    required this.totalLongKnmPerM,
    required this.distributedShortKnmPerM,
    required this.distributedLongKnmPerM,
  });

  /// Null when the load was designed; the reason otherwise.
  final ConcentratedLoadRefusal? refusal;

  /// b1 / a1, the number the refusal reports when it is above 1.5.
  final double ratio;

  final double pShortKnm, pLongKnm;
  final double s1Mm, s2Mm;
  final double widthShortMm, widthLongMm;
  final double extraShortKnmPerM, extraLongKnmPerM;
  final int spanDenominatorShort, spanDenominatorLong;

  /// The distributed load's own moments, carried here so the two are shown
  /// apart and only their sum is designed on.
  final double distributedShortKnmPerM, distributedLongKnmPerM;

  final double totalShortKnmPerM, totalLongKnmPerM;

  bool get refused => refusal != null;

  /// The clause this load was designed by, for the row.
  String get clause => '6-2-1-5-2, p.6-13';

  /// The refusal in words, with the number that produced it.
  String? get refusalLine => switch (refusal) {
    null => null,
    ConcentratedLoadRefusal.ratioAboveLimit =>
      'b1/a1 = ${ratio.toStringAsFixed(2)}, above 1.5: cl. 6-2-1-5-2 sends a '
          'panel with a concentrated load and this ratio to the one-way route',
    ConcentratedLoadRefusal.lineLoad =>
      'a line load on a two-way panel is cl. 6-2-1-5-1, p.6-11, which is the '
          'one-way route; this clause designs isolated concentrated loads only',
  };
}

/// The printed distribution for one concentrated load, or its refusal.
///
/// [shortSpanM] and [longSpanM] are the clear spans; [coverMm] and
/// [thicknessMm] are the panel's own, which is what the figure's spread uses.
/// [denominatorShort] and [denominatorLong] are the panel's own 8 / 10 / 12.
SlabConcentratedLoadResult designConcentratedLoad({
  required SlabConcentratedLoadInput load,
  required double shortSpanM,
  required double longSpanM,
  required double coverMm,
  required double thicknessMm,
  required int denominatorShort,
  required int denominatorLong,
  double distributedShortKnmPerM = 0,
  double distributedLongKnmPerM = 0,
}) {
  final a1 = shortSpanM;
  final b1 = longSpanM;
  final ratio = b1 / a1;

  ConcentratedLoadRefusal? refusal;
  if (load.isLineLoad) {
    refusal = ConcentratedLoadRefusal.lineLoad;
  } else if (ratio > 1.5) {
    refusal = ConcentratedLoadRefusal.ratioAboveLimit;
  }

  final s1Mm = load.t1Mm + 2 * coverMm + thicknessMm;
  final s2Mm = load.t2Mm + 2 * coverMm + thicknessMm;
  final widthShortMm = s2Mm + 0.4 * a1 * 1000;
  final widthLongMm = s1Mm + 0.4 * a1 * 1000 * (2 - a1 / b1);

  final pShort = load.pKnm * b1 / (a1 + b1);
  final pLong = load.pKnm * a1 / (a1 + b1);

  if (refusal != null) {
    return SlabConcentratedLoadResult(
      refusal: refusal,
      ratio: ratio,
      pShortKnm: pShort,
      pLongKnm: pLong,
      s1Mm: s1Mm,
      s2Mm: s2Mm,
      widthShortMm: widthShortMm,
      widthLongMm: widthLongMm,
      extraShortKnmPerM: 0,
      extraLongKnmPerM: 0,
      spanDenominatorShort: denominatorShort,
      spanDenominatorLong: denominatorLong,
      distributedShortKnmPerM: distributedShortKnmPerM,
      distributedLongKnmPerM: distributedLongKnmPerM,
      totalShortKnmPerM: distributedShortKnmPerM,
      totalLongKnmPerM: distributedLongKnmPerM,
    );
  }

  // kN, metres over metres: P over the span, divided by the width carrying it.
  final extraShort =
      pShort * a1 / denominatorShort / (widthShortMm / 1000);
  final extraLong = pLong * b1 / denominatorLong / (widthLongMm / 1000);

  return SlabConcentratedLoadResult(
    refusal: null,
    ratio: ratio,
    pShortKnm: pShort,
    pLongKnm: pLong,
    s1Mm: s1Mm,
    s2Mm: s2Mm,
    widthShortMm: widthShortMm,
    widthLongMm: widthLongMm,
    extraShortKnmPerM: extraShort,
    extraLongKnmPerM: extraLong,
    spanDenominatorShort: denominatorShort,
    spanDenominatorLong: denominatorLong,
    distributedShortKnmPerM: distributedShortKnmPerM,
    distributedLongKnmPerM: distributedLongKnmPerM,
    totalShortKnmPerM: distributedShortKnmPerM + extraShort,
    totalLongKnmPerM: distributedLongKnmPerM + extraLong,
  );
}

/// The wider of the two printed widths, for a row that prints one number.
double widestDistributionMm(SlabConcentratedLoadResult r) =>
    math.max(r.widthShortMm, r.widthLongMm);
