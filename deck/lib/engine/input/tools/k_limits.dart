// The flexure limit K_lim, derived from the steel grade rather than frozen.
//
// Loads!C15 is a grade table (Table 4-1 with no redistribution, Table 4-2 with
// it), Loads!C16 = k_a x C15 with k_a = 0.8, and Loads!C17 = ad_lim*(1 -
// ad_lim/2). At fy 400 with redistribution that is 0.8 x 0.32 = 0.256 and
// 0.256 x 0.872 = 0.223232, which is the number the slab, beam and footing
// engines each carried as a literal. At 420 it is 0.21725, at 600 0.19267, at
// 700 0.18000, so a beam or a footing at a grade other than 400 was being
// checked against the 400 limit.
//
// The app has no redistribution switch of its own, so it follows the sheet's
// live state, which is redistribution on.
double kKlimFor(double fy, {bool redistribution = true}) {
  const grades = [240.0, 350.0, 400.0, 420.0, 500.0, 600.0, 700.0];
  const withRedistribution = [0.40, 0.35, 0.32, 0.31, 0.29, 0.27, 0.25];
  const without = [0.50, 0.45, 0.42, 0.41, 0.39, 0.36, 0.33];
  final table = redistribution ? withRedistribution : without;
  final f = fy.clamp(grades.first, grades.last);
  var cMaxOverD = table.last;
  for (var i = 0; i < grades.length - 1; i++) {
    if (f <= grades[i + 1]) {
      cMaxOverD =
          table[i] +
          (f - grades[i]) *
              (table[i + 1] - table[i]) /
              (grades[i + 1] - grades[i]);
      break;
    }
  }
  final d = 0.8 * cMaxOverD;
  return d * (1 - d / 2);
}

/// The steel class the minimum-steel floor depends on, cl. 6-2-1-2-3 item 1,
/// printed 6-6 to 6-7 (PDF 197-198).
///
/// The clause prints one ratio and then two floors under it, and which floor
/// applies is decided by the **steel class**, not by the grade:
///
///   * the ratio shall not be less than 0.6 A_c / f_y, and not less than
///   * **0.25% of A_c for ordinary mild steel**, or
///   * **0.15% of A_c for high-strength deformed bars where f_cu <= 30**, and
///     **0.18% where f_cu >= 40**, with the value taken on a straight line
///     between the two for 30 < f_cu < 40.
///
/// The app has no steel-class input. It applies the deformed-bar floor, which
/// is right for the grades its tables carry and is still an assumption: a mild
/// slab at f_y 350 would need 0.25% and would be given 0.171%.
enum SlabSteelClass { mild, highStrength }

/// The steel class a grade implies, or null when the grade is not one the code
/// prints a class for.
///
/// The clause divides the world in two: ordinary mild steel at 0.25%, and
/// high-strength deformed bars at 0.15 to 0.18%. The grades of the code's own
/// table are 240 and 280 (mild) and 360 and above (deformed). A grade between
/// 280 and 360 is not one of the code's, and a slab on it is refused with the
/// reason rather than given the smaller floor: 0.6/320 is 0.188% and the mild
/// floor is 0.25%, so guessing here under-designs the slab by a quarter.
SlabSteelClass? slabSteelClassForFy(double fy) {
  if (fy <= 0) return null;
  if (fy <= 280) return SlabSteelClass.mild;
  if (fy >= 360) return SlabSteelClass.highStrength;
  return null;
}

/// The minimum steel of a slab, per metre of width, in mm2, from cl. 6-2-1-2-3.
///
/// One function for the three slab engines and the ribbed topping: the clause
/// has one ratio and two floors, and a second copy of that is how one engine
/// ends up with a floor another does not have. The floor is on the **gross**
/// section A_c = 1000 t, not on d.
///
/// Null when the steel class is not given: the class picks the floor, and a
/// caller that has not said which steel it is has not asked a question this
/// clause answers.
/// When in doubt, take the direction that adds steel, not the one that removes
/// it.
///
/// That rule is why a steel class nobody stated falls back to the mild floor
/// and not to the deformed one: 0.25% is the larger of the two, so a slab sized
/// on the stand-in is heavier than the clause asks and never lighter. The beam
/// engine has read its own floor this way since it was written (see
/// `beamMinSteelPercent`); the slabs were the outlier, applying the smaller
/// floor to every grade and under-designing by 31 per cent at f_y 350.
///
/// [slabSteelClassAssumed] tells a row that the floor it used is the stand-in,
/// so the row can say REVIEW rather than present it as the answer.
double? minimumSlabSteelPerMeterMm2({
  required double thicknessMm,
  required double fy,
  required double fcu,
  SlabSteelClass? steelClass,
}) {
  if (thicknessMm <= 0 || fy <= 0) return null;
  final ac = 1000 * thicknessMm;
  final base = 0.6 * ac / fy;
  final floor = (steelClass ?? SlabSteelClass.mild) == SlabSteelClass.mild
      ? 0.0025 * ac
      : (0.0015 + 0.00003 * (fcu - 30).clamp(0.0, 10.0)) * ac;
  return base > floor ? base : floor;
}

/// True when the grade has no class of its own, so the floor used above is the
/// mild stand-in rather than an answer.
bool slabSteelClassAssumed(double fy) => slabSteelClassForFy(fy) == null;
