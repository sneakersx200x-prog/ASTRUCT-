// Development length, laps and the bar-surface minimums, from the 2025 print.
//
// One module, because the beam, the slab and the footing engines all need it and
// a copy per engine is how two of them end up disagreeing.
//
// Every expression below is read off a page identified by its own footer:
//   Eq [4-66] on printed 4-50:  L_d = [α β η (f_y / γ_s)] / (4 f_bu) × φ
//   Eq [4-67] on printed 4-51:  f_bu = 0.30 √(f_cu / γ_c)
//   α, Table (4-7) on 4-52, β, Table (4-8) on 4-53, η per bar as noted below.
//   The minimums are item ج on 4-51, keyed on the bar's surface, not its grade.
//   The laps are items ج, د and ه on 4-58; the spacing between spliced bars is
//   item أ on 4-57.
//
// γ_s = 1.15 and γ_c = 1.50 are the printed values, read on p.3-5 (PDF 79),
// clause 3-2-1-2 «معامل خفض المقاومة γ», Eq [3-15-a] for γ_c and Eq [3-15-b]
// for γ_s. The clause names «التماسك» - bond - in its list of the effects the
// two factors apply to, which is what puts them on L_d. They used to be marked
// unconfirmed here; the page has now been read, and with γ_c = 1.50 Eq [4-66]
// gives 55.9φ where table (4-9) prints 55φ, so the two agree to within a
// rounding and the lap does not depend on which of them is used.

import 'dart:math' as math;

/// The bar's surface, which is what the minimums are keyed on.
enum BarSurface {
  /// Plain bars with side ridges: 35 φ or 400 mm, whichever is greater.
  plainWithRidges,

  /// Deformed bars: 40 φ or 300 mm, whichever is greater.
  deformed,
}

/// Where the bar sits in the pour, which sets η.
enum BarPosition {
  /// Horizontal tension bar with more than 300 mm of concrete cast below it.
  belowThreeHundredMm,

  /// Everything else, including every vertical bar and every compression bar.
  other,
}

/// Table (4-7) on 4-52: α, by the bar's end and the transverse steel present.
enum BarEnd {
  straight,
  hookU,
  hookL,
  hook150,
  hook180,

  /// A straight bar with no transverse steel within L_d. Tension 1.00.
  straightNoTransverse,

  /// A straight bar with transverse reinforcement within L_d. 0.70.
  straightWithTransverse,
}

/// Table (4-8) on 4-53: β, by the bar's surface and whether it is in tension.
double betaFor(BarSurface surface, {required bool tension}) =>
    switch ((surface, tension)) {
      (BarSurface.plainWithRidges, true) => 1.00,
      (BarSurface.plainWithRidges, false) => 0.70,
      (BarSurface.deformed, true) => 0.75,
      (BarSurface.deformed, false) => 0.45,
    };

/// Table (4-7) on 4-52: α, tension and compression.
///
/// The table has two groups and neither of them is a plain bar: the first is
/// «أسياخ نتوءات» and the second «الشبك الملحوم» (read at 1200 dpi on printed
/// 4-52, PDF 131). A plain bar therefore has no row in (4-7) and takes no
/// correction from it - α is 1.00 whatever its end shape. Its surface is
/// carried by β in table (4-8) instead, where a plain bar reads 1.00 in
/// tension against the deformed 0.75.
///
/// Every hook shape reads 0.75 in tension and 1.00 in compression: a hook buys
/// nothing in compression, because the print's compression column is 1.00 on
/// all five rows.
double alphaFor(
  BarEnd end, {
  required bool tension,
  required BarSurface surface,
}) {
  if (surface == BarSurface.plainWithRidges) return 1.00;
  return switch (end) {
    BarEnd.straight => 1.00,
    BarEnd.hookU ||
    BarEnd.hookL ||
    BarEnd.hook150 ||
    BarEnd.hook180 => tension ? 0.75 : 1.00,
    BarEnd.straightNoTransverse => 1.00,
    BarEnd.straightWithTransverse => 0.70,
  };
}

/// η, per bar: 1.30 for a horizontal tension bar with more than 300 mm of
/// concrete below it, 1.00 for everything else.
double etaFor(BarPosition position, {required bool tension}) =>
    tension && position == BarPosition.belowThreeHundredMm ? 1.30 : 1.00;

/// γ_s. Read from the print: clause 3-2-1-2 «معامل خفض المقاومة γ» on
/// printed p.3-5 (PDF 79), Eq [3-15-b], γ_s = 1.15.
///
/// The clause names the effects these factors are taken for - axial and
/// eccentric tension, bending, shear and torsion, bearing, and «التماسك»
/// (bond) - and bond is what puts development and lap lengths under them.
const double kGammaS = 1.15;

/// γ_c. Read from the print: the same clause on printed p.3-5 (PDF 79),
/// Eq [3-15-a], γ_c = 1.50.
///
/// This is the number the table agrees with, not one it merely tolerates:
/// جدول (٤-٩) on printed p.4-53 prints L_d in multiples of φ for η = 1.0, and
/// its footnote sends f_y above 500 to Eq [4-66]. The table governs up to
/// f_y = 500 and the equation above it.
const double kGammaC = 1.50;

/// Eq [4-67] on 4-51: the bond stress the bar develops, N/mm².
double bondStressNmm2({required double fcu, double gammaC = kGammaC}) =>
    0.30 * math.sqrt(fcu / gammaC);

/// Eq [4-66] on 4-50: the development length, mm, before the minimum is applied.
double ldFromEquation({
  required double phiMm,
  required double fy,
  required double fcu,
  required double alpha,
  required double beta,
  required double eta,
  double gammaS = kGammaS,
  double gammaC = kGammaC,
}) {
  final fbu = bondStressNmm2(fcu: fcu, gammaC: gammaC);
  return alpha * beta * eta * (fy / gammaS) / (4 * fbu) * phiMm;
}

/// The floor of item ج on 4-51: 35 φ or 400 mm for a plain bar with ridges,
/// 40 φ or 300 mm for a deformed bar, whichever is greater.
/// Which of the three rules sets L_d, and what each of them said.
///
/// L_d is the greater of the equation, table (4-9) and the floor of item ج on
/// 4-51, and which one governs moves with the grade: at fcu 30 and 35 the floor
/// of 40 phi governs, at 25 the table does. A row that prints only the total
/// hides that, and the number is one a reader checks against his own page.
({
  double equation,
  double? table,
  double minimum,
  double adopted,
  String governs,
  String governsAr,
})
ldBreakdownMm({
  required double phiMm,
  required double fy,
  required double fcu,
  required BarEnd end,
  BarSurface surface = BarSurface.deformed,
  BarPosition position = BarPosition.other,
  bool tension = true,
}) {
  final equation = ldFromEquation(
    phiMm: phiMm,
    fy: fy,
    fcu: fcu,
    alpha: alphaFor(end, tension: tension, surface: surface),
    beta: betaFor(surface, tension: tension),
    eta: etaFor(position, tension: tension),
    gammaS: kGammaS,
    gammaC: kGammaC,
  );
  final table = surface == BarSurface.deformed && tension
      ? table49LengthFor(phiMm: phiMm, fy: fy, fcu: fcu, end: end)
      : null;
  final minimum = ldMinimumMm(phiMm: phiMm, surface: surface);
  // The three candidates with the table only when the page printed it: a null
  // is not a zero entering a max, it is a candidate that does not exist.
  final adopted = <double>[
    equation,
    if (table != null) table,
    minimum,
  ].reduce(math.max);
  final governs = adopted == minimum
      ? 'the floor of item c on 4-51'
      : (table != null && adopted == table ? 'table 4-9' : 'Eq 4-66');
  final governsAr = adopted == minimum
      ? 'أرضية بند ج في 4-51'
      : (table != null && adopted == table ? 'جدول 4-9' : 'معادلة 4-66');
  return (
    equation: equation,
    table: table,
    minimum: minimum,
    adopted: adopted,
    governs: governs,
    governsAr: governsAr,
  );
}

double ldMinimumMm({required double phiMm, required BarSurface surface}) =>
    switch (surface) {
      BarSurface.plainWithRidges => math.max(35 * phiMm, 400),
      BarSurface.deformed => math.max(40 * phiMm, 300),
    };

/// The internal bend diameter D, printed 4-52 under table (4-7): 4 phi for a
/// 240 grade, 6 phi for a high-grade bar from 6 to 25 mm, 8 phi at 25 mm and
/// above. It is a diameter; the radius is D/2.
///
/// One function, because the stair module used to draw 4 phi for every bar
/// while the bar schedules used 6 phi: two answers for one bend, and the stair's
/// was tighter than the page allows on the bars it actually uses. At phi 12 the
/// crank needs cover + phi + 6 phi = 109 mm, not the 80 that 4 phi gave.
double bendDiameterFor({required double phiMm, double fy = 400}) =>
    fy <= 240 ? 4 * phiMm : (phiMm >= 25 ? 8 * phiMm : 6 * phiMm);

/// Table (4-9)'s multiple of φ for a deformed bar in tension at f_y 400, for a
/// given f_cu. READ at printed 4-53 on the 2025 print (PDF page 133): the column
/// for high-grade deformed bars at f_y 400 or 420, in tension. Every number
/// below matches the page, so this is the printed table and not a transcription
/// any more. A grade between two tabulated ones takes the next lower grade's
/// multiple, which is the larger of the two and so the safe side; below the
/// first grade the first multiple stands, above the last the last.
double table49MultipleTension(double fcu) {
  if (fcu <= kTable49DeformedTension.first.$1) {
    return kTable49DeformedTension.first.$2;
  }
  if (fcu >= kTable49DeformedTension.last.$1) {
    return kTable49DeformedTension.last.$2;
  }
  for (var i = 0; i < kTable49DeformedTension.length - 1; i++) {
    final (grade, multiple) = kTable49DeformedTension[i];
    final (nextGrade, _) = kTable49DeformedTension[i + 1];
    if (fcu >= grade && fcu < nextGrade) return multiple;
  }
  return kTable49DeformedTension.last.$2;
}

/// Which of table (4-9)'s columns a grade reads, or null when the page prints no
/// column for it. This is the one place that decides, so the three states cannot
/// drift apart across the engines that call [developmentLengthMm].
///
/// The page is printed 4-53 (PDF 133) of the 2025 print. Its heading row carries
/// three columns: 'f_y = 240 or 280, or 350' (mild steel, hooks required),
/// 'f_y = 400 or 420' and 'f_y >= 500'. The note above the table sends any steel
/// with f_y greater than 500 to Eq [4-66] instead of the table. So:
///
///   f_y <= 420        the '400 or 420' column, unscaled: one column for both
///                     grades, so multiplying it by f_y / 400 or by 420 / 400 is
///                     an invention and pushes the result under the printed
///                     number for a grade the column already covers.
///   420 < f_y <= 500  the 'f_y >= 500' column, used as a floor. The page prints
///                     no column headed for that band, so this is conservative
///                     on purpose: the column is tabulated for a higher grade
///                     than the one in hand, and the alternative - the equation
///                     alone - falls below it. At f_cu 45 a phi 12 straight bar
///                     at 450 answers 535.8 mm from the equation against 600 mm
///                     in the column, so the equation alone would anchor it 64 mm
///                     short. No grade in the band is in the app's list today
///                     (k_limits goes 420 -> 500), and the floor stays for the
///                     day one is added: an unreachable branch that answers
///                     short is a hidden branch.
///   f_y > 500         no table at all, per the note: null.
///
/// A null is not a zero here: [table49LengthFor] returns null and the caller
/// takes the equation's answer, which is what the page says to do.
double? table49MultipleFor({required double fcu, required double fy}) {
  if (fy > kTable49HighColumnFrom) return null;
  // From 420 up to and including 500 the '>= 500' column is the floor: at 500 it
  // is the page's own column, and between the two grades it is the conservative
  // reading of a page that prints no column for them.
  if (fy > kTable49LowColumnTo) return table49MultipleHighGrade(fcu);
  return table49MultipleTension(fcu);
}

/// The top grade of table (4-9)'s 'f_y = 400 or 420' column, and the grade its
/// 'f_y >= 500' column starts at. Both read at printed 4-53.
const double kTable49LowColumnTo = 420;
const double kTable49HighColumnFrom = 500;

/// Table (4-9)'s 'f_y >= 500' column, deformed bars in tension, as the multiple
/// of phi, keyed on f_cu. READ at printed 4-53 (PDF 133) on the 2025 print:
/// 67 at 25, 65 at 30, 57 at 35, 53 at 40, 50 at 45 and above.
///
/// The page prints '--' in this column at f_cu 20, so there is no number to take
/// there: [table49MultipleHighGrade] returns null below 25 and the equation
/// governs, rather than borrowing the other column's 60.
const List<(double, double)> kTable49HighGradeTension = [
  (25, 67),
  (30, 65),
  (35, 57),
  (40, 53),
  (45, 50),
];

/// Table (4-9)'s 'f_y >= 500' column as a multiple of phi, or null where the
/// page prints '--'. A grade between two tabulated ones takes the next lower
/// grade's multiple, the larger of the two.
double? table49MultipleHighGrade(double fcu) {
  if (fcu < kTable49HighGradeTension.first.$1) return null;
  if (fcu >= kTable49HighGradeTension.last.$1) {
    return kTable49HighGradeTension.last.$2;
  }
  for (var i = 0; i < kTable49HighGradeTension.length - 1; i++) {
    final (grade, multiple) = kTable49HighGradeTension[i];
    final (nextGrade, _) = kTable49HighGradeTension[i + 1];
    if (fcu >= grade && fcu < nextGrade) return multiple;
  }
  return kTable49HighGradeTension.last.$2;
}

/// Table (4-9) as a length for the column this grade reads, or null when the
/// page has no column for it. The hook footnote ** applies to both columns: a
/// hooked deformed bar takes 0.75 of the table.
double? table49LengthFor({
  required double phiMm,
  required double fy,
  required double fcu,
  BarEnd end = BarEnd.straight,
  bool tension = true,
}) {
  final multiple = table49MultipleFor(fcu: fcu, fy: fy);
  if (multiple == null) return null;
  // The hook footnote is a TENSION footnote. Table (4-7) on 4-52 prints 1.00
  // for every hook in its compression column, so a hooked bar in compression
  // takes the table's own number with no reduction. [tension] defaults to true
  // because the table path in this file is a tension path: the print tabulates
  // the columns for a deformed bar in tension and the compression route is the
  // equation with β from table (4-8).
  final hookFactor = tension && end != BarEnd.straight ? 0.75 : 1.0;
  return multiple * phiMm * hookFactor;
}

/// Table (4-9) as a length: the multiple of φ for this bar, with the table's own
/// footnote on hooks (a hooked deformed bar takes 0.75 of the table).
///
/// No f_y scaling. The table's own column is headed 'f_y = 400 or 420 N/mm2'
/// - one column for both grades, printed at 4-53 - so the multiple is the same
/// at 420 as at 400. This used to multiply by f_y / 400, which at 420 added 5%
/// the page does not have: 472.5 mm instead of the table's 450 at f_cu 30, and
/// 519.75 instead of 495 at 25. That error also moved which rule governs at
/// f_cu 25 - it made the table govern at 520 when the equation's 503 is the
/// larger of the three.
///
/// [fy] is still taken, because it picks the column: up to 420 the '400 or 420'
/// column, at 500 the 'f_y >= 500' column, nothing above 500 where the page's
/// note sends the bar to Eq [4-66]. [table49MultipleFor] decides.
///
/// Null when the page prints no value for this bar, and never 0.0: a length of
/// zero is a bar with no anchorage, which is a design, while "the table has no
/// row here" is the absence of one. This used to return `?? 0.0` and the two
/// were the same number.
double? table49LengthMm({
  required double phiMm,
  required double fy,
  required double fcu,
  BarEnd end = BarEnd.straight,
  bool tension = true,
}) => table49LengthFor(
    phiMm: phiMm, fy: fy, fcu: fcu, end: end, tension: tension);

/// The development length a bar is actually given: the equation's answer, never
/// below the surface's floor and never below the code's own table.
double developmentLengthMm({
  required double phiMm,
  required double fy,
  required double fcu,
  required BarSurface surface,
  BarEnd end = BarEnd.straight,
  BarPosition position = BarPosition.other,
  bool tension = true,
  double gammaS = kGammaS,
  double gammaC = kGammaC,
}) {
  // Footnote *** of table (4-9) on printed 4-53, in the page's own words: a
  // plain bar without a hook is not permitted. It is not a note to print beside
  // a number - there is no number to print, so the call refuses.
  if (tension &&
      surface == BarSurface.plainWithRidges &&
      end == BarEnd.straight) {
    throw ArgumentError(
      'a plain bar without a hook is not permitted in tension, printed 4-53',
    );
  }
  final fromEq = ldFromEquation(
    phiMm: phiMm,
    fy: fy,
    fcu: fcu,
    alpha: alphaFor(end, tension: tension, surface: surface),
    beta: betaFor(surface, tension: tension),
    eta: etaFor(position, tension: tension),
    gammaS: gammaS,
    gammaC: gammaC,
  );
  // Table (4-9) is tabulated for a deformed bar in tension only, in three
  // columns: '400 or 420', '>= 500', and nothing at all above 500 (the note
  // above the table sends that steel to Eq [4-66]). table49LengthFor picks the
  // column from f_y and returns null where the page prints no number; a null
  // here means the equation stands alone, which is the page's instruction and
  // not a value of zero. For a plain bar the equation's beta is 1.00 against the
  // deformed 0.75, so the equation is already the larger of the two and the
  // table adds nothing.
  final fromTable = surface == BarSurface.deformed && tension
      ? table49LengthFor(phiMm: phiMm, fy: fy, fcu: fcu, end: end)
      : null;
  return <double>[
    fromEq,
    if (fromTable != null) fromTable,
    ldMinimumMm(phiMm: phiMm, surface: surface),
  ].reduce(math.max);
}

/// Item ج of 4-2-5-4-1 on 4-58: a tension lap is 1.3 L_d when the steel at the
/// section is less than twice what is required, or when more than half of it is
/// spliced there. Otherwise the lap is L_d. The 1.3 is read at 4x on the 2025
/// copy; an earlier reading of 1.5 was wrong.
double tensionLapMm({
  required double ldMm,
  required bool lessThanTwiceRequired,
  required bool moreThanHalfSpliced,
}) => lessThanTwiceRequired || moreThanHalfSpliced ? 1.3 * ldMm : ldMm;

/// Item د on 4-58: compression laps may all be made at one section, and the lap
/// is the compression development length.
double compressionLapMm({required double ldCompressionMm}) => ldCompressionMm;

/// Item ه on 4-58: no lap splices at all in a member in axial tension.
bool lapsPermitted({required bool axialTension}) => !axialTension;

/// Item ب on 4-57, with fig (4-28-c): tension laps are staggered, and the
/// distance between the centres of two laps is at least 1.3 times the lap
/// length.
///
/// A different rule from item ج on 4-58, which is the lap length itself (1.3 Ld
/// when the steel at the section is less than twice what is required, or when
/// more than half of it is spliced there). One is how long a lap is, the other
/// is where the laps sit relative to each other; a stair can satisfy ج and fail
/// ب, and a row that said "covered by ج" would be saying the wrong one was
/// checked.
bool lapStaggerOk({required double lapMm, required double centresMm}) =>
    centresMm + 1e-6 >= 1.3 * lapMm;

/// Item أ on 4-57: the clear distance between the axes of any two spliced bars
/// is not more than 150 mm or 20% of the lap length, whichever is less.
double maxSplicedBarSpacingMm({required double lapMm}) =>
    math.min(150, 0.20 * lapMm);

/// Table (4-9) on 4-53 as read: L_d as a multiple of φ at η = 1.0, deformed
/// bars in tension, by fcu. Read at printed 4-53 (PDF 133) on the 2025 print; the
/// page's footnotes are enforced beside it - ** a hooked bar takes 0.75 of the
/// table, *** a plain bar without a hook is not permitted, * the minimum of item
/// ج on 4-51 applies. The app treats it as a floor: Eq [4-66] lands under it at
/// f_cu 20, 25 and 30 by up to 2.8 percent, and the table is the code's own
/// tabulation for those grades.
const List<(double, double)> kTable49DeformedTension = [
  (20, 60),
  (25, 55),
  (30, 50),
  (35, 45),
  (40, 42),
  (45, 40),
];

/// Table (4-9)'s mild-steel column. It is here so the cross-check can say what
/// it does not reproduce: the table does not state the f_y behind this column,
/// and Eq [4-66] at f_y 400 does not reproduce it, so the app does not use it.
const List<(double, double)> kTable49MildTension = [
  (20, 38),
  (25, 36),
  (30, 35),
  (35, 35),
  (40, 35),
  (45, 35),
];

/// The two footnotes of Table (4-9): a hooked deformed bar takes 0.75 of the
/// table, and a plain bar without a hook is not permitted at all.
double table49Factor({
  required BarSurface surface,
  required BarEnd end,
  required bool tension,
}) {
  if (tension &&
      surface == BarSurface.plainWithRidges &&
      end == BarEnd.straight) {
    throw ArgumentError(
      'a plain bar without a hook is not permitted in tension',
    );
  }
  // A hook shortens the table in tension only. Table (4-7) on 4-52 prints 1.00
  // in its compression column for all five end shapes, so a hooked bar in
  // compression takes the table unscaled.
  final hooked = tension && end != BarEnd.straight;
  return hooked ? 0.75 : 1.0;
}

// ---------------------------------------------------------------------------
// The lap table, printed p.4-53 table (4-9), "طول التماسك للأسياخ المفردة L_d
// مضاعف من قطر المَسيخ", and the floor of p.4-51 item (ج).
//
// This is the code's own source for a lap while fy <= 500, and the equation
// [4-66] is not: the table's footnote says the equation is used where the yield
// stress is above 500 N/mm2. The two paths were living in different files
// (`dxf/column_dxf.dart` and `bar_schedule.dart`) and giving two numbers for the
// same bar - 660 mm against 693 mm at fcu 25, fy 420, phi 12 - so the table is
// here now, one implementation, and the equation path says what it is for.
//
// gamma_c: the value this file's equation path uses is not the one the table
// stands on. `kGammaC` is recorded as unconfirmed in this file's own header, so
// a length that comes from the equation is a length whose factor nobody has
// read; a length that comes from the table is the printed number times the
// diameter.

/// The stirrup steel grade, in N/mm2. A link is cut to a bend diameter that
/// depends on its grade, and the beam half that designs shear and the half that
/// cuts the link have to agree on it: one beam was designed on 240 and had its
/// links cut for 400, which is 6 phi instead of the table's 4 phi - 25 to 38 mm
/// long on every link, and a link cut long does not close inside the cover.
///
/// Named here so the two halves agree today, and so the day the stirrup grade
/// becomes project data this constant is the one place that changes.
const double kStirrupFyMpa = 240;

/// The printed page of the lap table.
const String kLapTablePage = '4-53';

/// The table's factor, in bar diameters, or null where the cell is a dash: a
/// dash is not a zero and does not go on a sheet as a number.
double? lapFactorTable9(double fcu, double fy, {bool tension = true}) {
  if (fy >= 450) {
    if (!tension) return 40;
    if (fcu < 25) return null; // fy 500 is not permitted at fcu 20
    if (fcu < 30) return 67;
    if (fcu < 35) return 65;
    if (fcu < 40) return 57;
    if (fcu < 45) return 53;
    return 50;
  }
  if (fy >= 350) {
    if (!tension) return 40;
    if (fcu < 25) return 60;
    if (fcu < 30) return 55;
    if (fcu < 35) return 50;
    if (fcu < 40) return 45;
    if (fcu < 45) return 42;
    return 40;
  }
  // fy 240 and 280
  if (!tension) return 35;
  if (fcu < 25) return 38;
  if (fcu < 30) return 36;
  return 35;
}

/// The lap length the table prints, mm, with the floor of p.4-51 item (ج):
/// never under 40 phi or 300 mm.
double? lapLengthTable9Mm({
  required double fcu,
  required double fy,
  required double diaMm,
  bool tension = true,
}) {
  final factor = lapFactorTable9(fcu, fy, tension: tension);
  if (factor == null) return null;
  final printed = factor * diaMm;
  final floor = 40 * diaMm > 300 ? 40 * diaMm : 300.0;
  return printed > floor ? printed : floor;
}

/// True while the table governs a lap: the printed footnote sends the equation
/// to fy above 500 only.
bool lapTableGoverns(double fy) => fy <= 500;
