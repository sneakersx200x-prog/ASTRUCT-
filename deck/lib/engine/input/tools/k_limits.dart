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
//
// One home for the two printed tables. Table 4-1 (printed p.4-6, PDF 85) is the
// limit with no redistribution; Table 4-2 (printed p.4-7, PDF 86) is the same
// seven rows with it, k_a = 0.8. The tables print c/d and a resistance
// coefficient; only c/d is carried here, because c/d is what every engine uses
// and the coefficient is its arithmetic: Rmax = 0.67 kKlim to the print's
// rounding. A second column nobody designs from would be a second number to
// drift.
class FlexureLimitRow {
  const FlexureLimitRow(this.fy, this.cmaxOverD);

  /// Steel grade, N/mm2.
  final double fy;

  /// The limit on c/d printed in the table for this grade.
  final double cmaxOverD;

  /// a_max/d at the limit: the 0.8 block over the limit c/d.
  double get blockOverD => 0.8 * cmaxOverD;
}

/// Table 4-1, printed p.4-6 (PDF 85): «الحد الأقصى للعزم ... ونسبة صلب التسليح
/// القصوى ومساحة العمق», the limit with no redistribution.
const List<FlexureLimitRow> kTable41 = [
  FlexureLimitRow(240, 0.50),
  FlexureLimitRow(350, 0.45),
  FlexureLimitRow(400, 0.42),
  FlexureLimitRow(420, 0.41),
  FlexureLimitRow(500, 0.39),
  FlexureLimitRow(600, 0.36),
  FlexureLimitRow(700, 0.33),
];

/// Table 4-2, printed p.4-7 (PDF 86): the limit with redistribution. This is
/// the state the app designs in, and the state [kKlimFor] defaults to.
const List<FlexureLimitRow> kTable42 = [
  FlexureLimitRow(240, 0.40),
  FlexureLimitRow(350, 0.35),
  FlexureLimitRow(400, 0.32),
  FlexureLimitRow(420, 0.31),
  FlexureLimitRow(500, 0.29),
  FlexureLimitRow(600, 0.27),
  FlexureLimitRow(700, 0.25),
];

/// The table row for a grade, interpolated between the printed grades the way
/// the table is read between its own rows. A grade outside the printed rows is
/// clamped to the end row and the design keeps the real f_y; the caller that
/// needs to say so names the clamp.
FlexureLimitRow rMaxRowFor(double fy, {bool redistribution = true}) {
  final table = redistribution ? kTable42 : kTable41;
  final double f = fy.clamp(table.first.fy, table.last.fy).toDouble();
  for (var i = 0; i < table.length - 1; i++) {
    if (f <= table[i + 1].fy) {
      final t = (f - table[i].fy) / (table[i + 1].fy - table[i].fy);
      return FlexureLimitRow(
        f,
        table[i].cmaxOverD + t * (table[i + 1].cmaxOverD - table[i].cmaxOverD),
      );
    }
  }
  return table.last;
}

/// The resistance coefficient on the f_cd basis, from the printed row:
/// k = 0.8 (c/d)(1 − 0.4 (c/d)). At f_y 400 with redistribution it is
/// 0.223232, the number every engine carried as a literal.
double kKlimFor(double fy, {bool redistribution = true}) {
  final d = rMaxRowFor(fy, redistribution: redistribution).blockOverD;
  return d * (1 - d / 2);
}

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
/// The concrete design strength, N/mm2: 0.67 f_cu / 1.5.
///
/// One function because it was written by hand in fourteen places, and a
/// constant copied fourteen times agrees today and parts tomorrow. The 0.67 and
/// the 1.5 are the code's, not this file's.
double fcdOf(double fcu) => 0.67 * fcu / 1.5;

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
