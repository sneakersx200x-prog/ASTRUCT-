// ---------------------------------------------------------------------------
// بند ٥، ص.٦-٧، من 6-2-1-2-3 «التسليح»:
//
//   «ألا تقل مساحة مقطع أسياخ التسليح السفلية والممتدة إلى الركائز عن ثلث
//    مساحة مقطع التسليح الموجب المستعمل في منتصف البحر.»
//
// Read at 400 dpi from PDF 198; the footer prints ٦-٧ and the offset on that
// page is +191, so the printed page is 6-7.
//
// This is a floor on what reaches the support, not a licence to cut. The bars
// that run to the support carry at least a third of the sagging steel at
// mid-span. بند ٣ is the other rule over the same bars and says what may be
// curtailed and how far; a cut that leaves less than this third at the support
// is outside بند ٣ whatever its length. The two are read together and neither
// is allowed to undo the other.
// ---------------------------------------------------------------------------

/// One third: the share of the mid-span positive steel that has to reach the
/// support, بند ٥ of 6-2-1-2-3, printed p.6-7.
const double kSlabSupportBottomShare = 1 / 3;

/// بند ٥ for one direction: what has to reach the support, against what does.
class SlabSupportBottomSteel {
  const SlabSupportBottomSteel({
    required this.midSpanPositiveMm2PerM,
    required this.providedAtSupportMm2PerM,
  });

  /// The sagging steel at mid-span, mm²/m, the clause's own reference area.
  final double midSpanPositiveMm2PerM;

  /// The bottom steel that actually runs to the support face, mm²/m.
  final double providedAtSupportMm2PerM;

  /// One third of the mid-span positive steel.
  double get requiredMm2PerM => midSpanPositiveMm2PerM * kSlabSupportBottomShare;

  /// A tolerance of 1e-9 keeps a bar line computed two ways from reading as a
  /// failure: the areas are products of the same numbers and differ only in
  /// the last bit.
  bool get meets => providedAtSupportMm2PerM + 1e-9 >= requiredMm2PerM;

  /// Zero when the clause is met; otherwise the area that is missing.
  double get shortfallMm2PerM =>
      meets ? 0.0 : requiredMm2PerM - providedAtSupportMm2PerM;

  /// The line the screen prints, with the substitution written out.
  String get lineAr {
    final String state = meets
        ? 'مطابق: ${_f(providedAtSupportMm2PerM)} ≥ ثلث الموجب ${_f(requiredMm2PerM)}'
        : 'ناقص: ${_f(providedAtSupportMm2PerM)} أقل من ثلث الموجب '
            '${_f(requiredMm2PerM)} بفرق ${_f(shortfallMm2PerM)}';
    return 'حديد سفلي عند الركيزة بند ٥ (ص.٦-٧): $state '
        '(الموجب في منتصف البحر ${_f(midSpanPositiveMm2PerM)} مم²/م)';
  }

  /// The same line in English, for the report.
  String get lineEn {
    final String state = meets
        ? 'meets: ${_f(providedAtSupportMm2PerM)} is at least a third of the '
            'mid-span positive ${_f(requiredMm2PerM)}'
        : 'short: ${_f(providedAtSupportMm2PerM)} is below a third of the '
            'mid-span positive ${_f(requiredMm2PerM)} by '
            '${_f(shortfallMm2PerM)}';
    return 'bottom steel at the support, item 5 (p.6-7): $state '
        '(mid-span positive ${_f(midSpanPositiveMm2PerM)} mm²/m)';
  }

  static String _f(double v) => v.toStringAsFixed(1);
}

/// بند ٦، ص.٦-٧، من 6-2-1-2-3:
///
///   «في حالة استعمال شبك التسليح فإنه يجب الالتزام بالشرط الوارد في الفقرة
///    السابقة.»
///
/// Item 6 adds no arithmetic: it says a welded mesh is not exempt from item 5.
/// The function is named anyway, because the way this clause goes wrong is a
/// mesh path that computes its own area and never asks the third - and a second
/// path is what a named entry point prevents. It delegates rather than copying,
/// so the two can never drift apart.
SlabSupportBottomSteel slabWeldedMeshSupportBottomSteel({
  required double midSpanPositiveMm2PerM,
  required double meshAtSupportMm2PerM,
}) => slabSupportBottomSteel(
  midSpanPositiveMm2PerM: midSpanPositiveMm2PerM,
  providedAtSupportMm2PerM: meshAtSupportMm2PerM,
);

/// بند ٥ for one direction. A negative area is a caller's mistake, not a
/// design: it throws rather than returning a requirement built on nonsense.
SlabSupportBottomSteel slabSupportBottomSteel({
  required double midSpanPositiveMm2PerM,
  required double providedAtSupportMm2PerM,
}) {
  if (midSpanPositiveMm2PerM < 0) {
    throw ArgumentError.value(
      midSpanPositiveMm2PerM,
      'midSpanPositiveMm2PerM',
      'a steel area is not negative',
    );
  }
  if (providedAtSupportMm2PerM < 0) {
    throw ArgumentError.value(
      providedAtSupportMm2PerM,
      'providedAtSupportMm2PerM',
      'a steel area is not negative',
    );
  }
  return SlabSupportBottomSteel(
    midSpanPositiveMm2PerM: midSpanPositiveMm2PerM,
    providedAtSupportMm2PerM: providedAtSupportMm2PerM,
  );
}
