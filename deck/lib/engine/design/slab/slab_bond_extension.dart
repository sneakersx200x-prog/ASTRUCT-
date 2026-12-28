// ---------------------------------------------------------------------------
// بند ٢، ص.٦-٧، من 6-2-1-2-3 «التسليح»:
//
//   «يتم رص أسياخ التسليح بحيث تغطى كافة مناطق الشد، وتمتد بعد نهايتها لمسافة
//    تساوي الطول اللازم للرباط طبقا للبند (٤-٢-٥).»
//
// Read at 400 dpi from PDF 198; the footer prints ٦-٧ (offset +191). The page
// prints the cross-reference as ٥-٢-٤ - every group reversed - so the clause it
// points at is 4-2-5, and that is how it is written here.
//
// Two things are asked in one sentence and they are checked as two: every
// tension zone has bars in it, and every bar runs on past the end of its zone
// by the bond length. The second is what a bar that stops at the support face
// fails, which is the defect this clause was filed as.
// ---------------------------------------------------------------------------

/// The share of the bond length a hooked bar develops in its straight run, from
/// his own Bars!I46: a hooked bar counts 0.75 Ld of anchorage. The hook itself
/// carries the rest, so the straight extension asked for is 0.75 Ld and not Ld.
const double kSlabHookedBondCredit = 0.75;

/// بند ٢ for one bar end: the tension zone it serves, where the bar stops, and
/// the bond length 4-2-5 gives for that bar.
class SlabTensionZoneCoverage {
  const SlabTensionZoneCoverage({
    required this.zoneEndMm,
    required this.barEndMm,
    required this.bondMm,
    required this.hooked,
  });

  /// Where the tension zone ends, measured along the bar, mm.
  final double zoneEndMm;

  /// Where the bar's steel stops, measured the same way, mm.
  final double barEndMm;

  /// The bond length of 4-2-5 for this bar, mm.
  final double bondMm;

  /// Whether the bar is hooked at this end. A straight bar has to develop the
  /// whole bond length; a hooked one develops part of it in the hook.
  final bool hooked;

  /// The extension the clause asks for past the zone end: Ld, or 0.75 Ld where
  /// the bar is hooked.
  double get requiredExtensionMm =>
      hooked ? kSlabHookedBondCredit * bondMm : bondMm;

  /// The extension the bar actually has.
  double get providedExtensionMm => barEndMm - zoneEndMm;

  bool get covers => providedExtensionMm + 1e-6 >= requiredExtensionMm;

  /// Zero when the clause is met; otherwise what is missing.
  double get shortfallMm =>
      covers ? 0.0 : requiredExtensionMm - providedExtensionMm;

  String get lineEn {
    final String state = covers
        ? 'meets: ${_f(providedExtensionMm)} mm past the zone end against '
            '${_f(requiredExtensionMm)} required'
        : 'short: ${_f(providedExtensionMm)} mm past the zone end against '
            '${_f(requiredExtensionMm)} required, ${_f(shortfallMm)} missing';
    return 'item 2 (p.6-7): $state (bond length ${_f(bondMm)} mm from 4-2-5, '
        '${hooked ? "hooked" : "straight"})';
  }

  static String _f(double v) => v.toStringAsFixed(0);
}

/// بند ٢ for one bar end. A negative bond length is a caller's mistake, not a
/// design, and it throws rather than reporting a coverage built on it.
SlabTensionZoneCoverage slabTensionZoneCoverage({
  required double zoneEndMm,
  required double barEndMm,
  required double bondMm,
  required bool hooked,
}) {
  if (bondMm <= 0) {
    throw ArgumentError.value(bondMm, 'bondMm', 'a bond length is positive');
  }
  return SlabTensionZoneCoverage(
    zoneEndMm: zoneEndMm,
    barEndMm: barEndMm,
    bondMm: bondMm,
    hooked: hooked,
  );
}
