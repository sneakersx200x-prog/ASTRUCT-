// ---------------------------------------------------------------------------
// بند ٨، ص.٦-٦، من 6-2-1-2-3:
//
//   «يجب حساب العزوم السالبة في منتصف البحور عند تعرض البلاطات المستمرة لأحمال
//    حية ثقيلة (p > 2g)، وفي الحالات التي يتم فيها صب البلاطات والكمرات ميلثيا
//    (Monolithically) يُسمح بتخفيض العزوم السالبة في منتصف البحور الناتجة من
//    الأحمال الحية فقط إلى نصف قيمتها، وذلك نتيجة لمقاومة الكمرات الحاملة
//    للانحناء. وتؤخذ العزوم السالبة في منتصف البحور الداخلية طبقاً للمعادلة
//    (٦-٥).»
//
// Read at 400 dpi from PDF 197; the footer prints ٦-٦ (offset +191). The page
// prints the equation as (٥-٦), groups reversed, so it is 6-5.
//
// Two conditions and one permission, and this is the clause that the sheet's
// 0.75 on the support moments has to answer to. The permission is for a
// reduction of the negative moment *from the live load only*, and only where
// the live load is heavy against the dead (p > 2g) and the slab and its beams
// are cast monolithically. Where either condition fails the negative moment
// takes its full value: a reduction taken without them is less top steel than
// the section is asked for, which is the one direction a slab cannot be wrong
// in and stay safe.
//
// The number applied here is the workbook's own 0.75 (sl_red, Slabs!AF), not a
// number this clause prints - the clause halves the live part, the sheet scales
// the whole coefficient. Putting the sheet's number under the clause's
// conditions is a reading, and it is written down as one: it makes the sheet's
// reduction apply where the clause allows a reduction at all, and nowhere else.
// ---------------------------------------------------------------------------

/// The factor the workbook applies to its negative-moment coefficients, Slabs!
/// AF: 0.75. It is the sheet's number, not one the clause prints.
const double kSlabNegativeReductionFactor = 0.75;

/// The live-to-dead ratio above which the clause calls the live load heavy:
/// p > 2g.
const double kSlabHeavyLiveRatio = 2.0;

/// بند ٨'s decision for one panel.
class SlabNegativeReduction {
  const SlabNegativeReduction({
    required this.liveKnm2,
    required this.deadKnm2,
    required this.monolithic,
  });

  final double liveKnm2;
  final double deadKnm2;

  /// Whether the slab and its beams are cast monolithically.
  final bool monolithic;

  /// p > 2g, the clause's own test for a heavy live load.
  bool get liveIsHeavy => liveKnm2 > kSlabHeavyLiveRatio * deadKnm2;

  /// True only where the clause allows a reduction at all.
  bool get allowed => liveIsHeavy && monolithic;

  /// The factor the negative moments are multiplied by: the sheet's 0.75 where
  /// the clause allows a reduction, and 1.0 - the full moment - where it does
  /// not.
  double get factor => allowed ? kSlabNegativeReductionFactor : 1.0;

  /// The line the report prints, naming the condition that decided.
  String get lineEn {
    if (allowed) {
      return 'item 8 (p.6-6): the negative moments take the sheet\'s 0.75 - '
          'the live load ${_f(liveKnm2)} is over twice the dead '
          '${_f(deadKnm2)} and the slab is cast monolithic';
    }
    final String why = !liveIsHeavy
        ? 'the live load ${_f(liveKnm2)} is not over twice the dead '
            '${_f(deadKnm2)}'
        : 'the slab is not cast monolithically with its beams';
    return 'item 8 (p.6-6): the negative moments keep their full value - $why';
  }

  static String _f(double v) => v.toStringAsFixed(1);
}

/// بند ٨ for one panel. A negative load is a caller's mistake, not a design.
SlabNegativeReduction slabNegativeReduction({
  required double liveKnm2,
  required double deadKnm2,
  required bool monolithic,
}) {
  if (liveKnm2 < 0) {
    throw ArgumentError.value(liveKnm2, 'liveKnm2', 'a load is not negative');
  }
  if (deadKnm2 < 0) {
    throw ArgumentError.value(deadKnm2, 'deadKnm2', 'a load is not negative');
  }
  return SlabNegativeReduction(
    liveKnm2: liveKnm2,
    deadKnm2: deadKnm2,
    monolithic: monolithic,
  );
}
