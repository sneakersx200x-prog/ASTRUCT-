import 'dart:math' as math;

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

/// Eq [4-27], printed p.4-18 (PDF 98): «q_umax = 0.70 sqrt(f_cu/gamma_c) N/mm2،
/// وبحد أقصى ٤٫٤ ن/مم² ويمكن أن تؤخذ قيم q_umax من الجدول (٤-٣)».
///
/// The cap is the print's, and Table 4-3's own last row is it: f_cu 60 prints
/// 4.40 while the uncapped expression gives 4.43. Without the cap a section at
/// f_cu 60 or over is allowed a stress the clause does not allow - the unsafe
/// direction, because q_umax is the ceiling a section is refused above.
double qUmaxFor(double fcu, {double gammaC = 1.5}) {
  final v = 0.70 * math.sqrt(fcu / gammaC);
  return v < 4.4 ? v : 4.4;
}
