// What cl 6-7-1 puts under a foundation's steel and its depth, by name.
//
// Printed p.6-69, "الأساسات - اعتبارات عامة", read off the page:
//
//   item 2: the least tensile steel is 0.25 percent of the gross concrete area
//           Ac for mild steel, and for deformed high-strength steel 0.15 percent
//           where f_cu <= 30 N/mm2, 0.18 percent where f_cu >= 40, and the
//           linear relation between the two in between. Never fewer than five
//           12 mm bars per metre in a strip footing.
//   item 3: shrinkage and temperature steel is at least 0.10 percent of Ac, and
//           never less than 2 percent of the main steel where it is
//           perpendicular to the tensile steel.
//   item 5: a reinforced footing is at least 300 mm thick and a pile cap at
//           least 400 mm, and never less than the smaller column dimension.
//
// These were four literals inside the cap engine - 0.0025, 0.0015, 0.0018 and
// `0.0015 + (fcu - 30) / 10 * 0.0003` - which reads as a lookup table written
// as an if. The interpolation is a relation the clause states, so it is a
// function here, and the constants carry the item and the page they came from.

/// cl 6-7-1 item 2, p.6-69: the least tensile steel, as a fraction of Ac.
const double kFoundationSteelMild = 0.0025;

/// item 2: the deformed-steel floor at or below [kFoundationFcuLow].
const double kFoundationSteelDeformedLowFcu = 0.0015;

/// item 2: the deformed-steel floor at or above [kFoundationFcuHigh].
const double kFoundationSteelDeformedHighFcu = 0.0018;

/// item 2: the two grades the clause states, N/mm2.
const double kFoundationFcuLow = 30;
const double kFoundationFcuHigh = 40;

/// item 2: never fewer than five bars of this size per metre in a strip
/// footing. The cap applies it too: a cap is a footing's cousin and the floor
/// is the least steel the clause allows, not a strip-footing-only rule.
const int kFoundationStripMinBarsPerMetre = 5;
const double kFoundationStripMinBarMm = 12;

/// item 3: shrinkage and temperature steel, and its relation to the main steel.
const double kFoundationShrinkageSteel = 0.0010;
const double kFoundationShrinkageOfMain = 0.02;

/// item 5: the two depths the clause puts a floor under.
const double kFootingMinThicknessMm = 300;
const double kPileCapMinThicknessMm = 400;

/// The fraction of Ac that item 2 asks for at this grade.
///
/// [deformed] is the steel the project uses: mild steel takes the one figure,
/// deformed steel the two stated grades and the straight line between them. The
/// line is not an approximation the app chose - the clause prints
/// `30 < f_cu < 40` as "the ratio is taken from the linear relation between the
/// two" - so a grade in between must land between, and a grade below the low
/// one takes the low figure rather than falling off the table.
double foundationSteelRatio({
  required double fcu,
  required bool deformed,
}) {
  if (!deformed) return kFoundationSteelMild;
  if (fcu <= kFoundationFcuLow) return kFoundationSteelDeformedLowFcu;
  if (fcu >= kFoundationFcuHigh) return kFoundationSteelDeformedHighFcu;
  final double t =
      (fcu - kFoundationFcuLow) / (kFoundationFcuHigh - kFoundationFcuLow);
  return kFoundationSteelDeformedLowFcu +
      t * (kFoundationSteelDeformedHighFcu - kFoundationSteelDeformedLowFcu);
}

/// The least tensile steel per metre of a foundation [thicknessMm] deep, mm2/m:
/// the percentage floor and the five-bar floor, whichever is larger.
double foundationTensileSteelPerMetre({
  required double fcu,
  required bool deformed,
  required double thicknessMm,
}) {
  final double byRatio =
      foundationSteelRatio(fcu: fcu, deformed: deformed) * 1000 * thicknessMm;
  final double byBars = kFoundationStripMinBarsPerMetre *
      3.14159265358979 *
      kFoundationStripMinBarMm *
      kFoundationStripMinBarMm /
      4;
  return byRatio > byBars ? byRatio : byBars;
}
