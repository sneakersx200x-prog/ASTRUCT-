// ECP 203-2025, cl 6-4-5-1, printed p.6-45: the effective length H0 of a
// column is its clear height times a ratio, and the ratio is read from one of
// two printed tables by the end condition at each end.
//
// The printed tables are جدول (٦-١٠-١-أ) «نسبة (H0/H) للأعمدة في المباني
// المقيدة» and جدول (٦-١٠-١-ب) «نسبة (H0/H) للأعمدة في المباني غير المقيدة»,
// both on ص.٦-٤٥ (PDF 236), under cl 6-4-5-1 point 3. The app used to call them
// table 6-1 and table 6-2 and carried the unbraced one as "unverified, the
// second caption was not read at 900 dpi". Both tables were read off the page
// on 29 Dec 2026 at 300 dpi, and all eighteen cells and all three dashes below
// are what the print shows:
//
// جدول (٦-١٠-١-أ), braced - columns are the bottom end case 1, 2, 3:
//   top 1: 0.75 / 0.80 / 0.90    top 2: 0.80 / 0.85 / 0.95
//   top 3: 0.90 / 0.95 / 1.00
//
// جدول (٦-١٠-١-ب), unbraced - the same three columns against four top rows:
//   top 1: 1.20 / 1.30 / 1.60    top 2: 1.30 / 1.50 / 1.80
//   top 3: 1.60 / 1.80 / --      top 4: 2.20 / -- / --
//
// The dash is a verdict, not a missing number. جدول (٦-١٠-١-ب) prints no ratio
// for top 3 with bottom 3, top 4 with bottom 2 and top 4 with bottom 3, so a
// column with that pair of ends is refused rather than given a number the paper
// does not print. جدول (٦-١٠-١-أ) stops at case 3, so a case-4 end in a braced
// building is not in that table either.
//
// The four cases, printed above the two tables on the same page:
//   case 1: the end is cast monolithically with beams or slabs whose depth is
//           not less than the column side in the direction of analysis - and
//           the page adds that an end on footings counts as THIS case when the
//           footings are designed to carry moments
//   case 2: the end is cast monolithically with beams or slabs whose depth is
//           LESS than the column side in the direction of analysis
//   case 3: the end is connected to members not designed to prevent rotation
//           but which give some restraint
//   case 4: the end is not restrained against sway or rotation, as a cantilever
//           column
//
// This file carried the first two the wrong way round: case 1 was written as
// "the end rests on a base not designed to resist moments", which is not a case
// at all - it is item ب on p.6-45, the sentence that gives alpha = 10. The
// tables settle which order is right without reading a word of the definitions:
// the ratio RISES from column 1 to column 3 in both tables (0.75 / 0.80 / 0.90
// braced, 1.20 / 1.30 / 1.60 unbraced), so column 1 is the most restrained end
// and column 3 the least - and a monolithic end on beams at least as deep as
// the column is the most restrained end the page defines.
//
// The order matters to a cell: a column on a footing designed for moments reads
// (1,1) - 0.75 braced, 1.20 unbraced - and not (2,1).
//
// The same clause prints the general route as well - Eq [6-33a/b] braced and
// Eq [6-34a/b] unbraced, with alpha from Eq [6-35] over the stiffness of the
// members meeting the joint - and the tables are the route it allows for an
// ordinary building. The tables are what is taken here, and the ratio always
// names the table and the pair it came from.
import '../../input/project/project.dart';


/// The end condition at one end of a column, cl 6-4-5-1, printed p.6-45.
enum ColumnEndCase {
  // The four cases of p.6-45, in the page's own words. Case 1 used to carry the
  // footing clause inside it and case 2 carried case 1's text, so a chip that
  // said "base not designed to resist moments" gave alpha = 1 - the shortest
  // effective length and the lightest column - to an engineer who picked it
  // believing he had picked the worst end. The footing is its own question now
  // (see [ColumnsConfig.baseMomentDesigned]), because the page makes it one:
  // item ب gives alpha = 10 at an end on a base not designed for moment,
  // whatever case that end is.
  one(
    1,
    'case 1: monolithic with beams or slabs at least the column side deep',
  ),
  two(2, 'case 2: monolithic with beams or slabs shallower than the column'),
  three(
    3,
    'case 3: members not designed to prevent rotation but giving some '
        'resistance',
  ),
  four(
    4,
    'case 4: not restrained against sway or rotation, like a cantilever column',
  );

  const ColumnEndCase(this.number, this.label);

  final int number;
  final String label;
}

/// The end case the project states for its columns, from its own cell.
///
/// One reader, because every path that designs a column has to state the same
/// ends: the columns screen, the footings under them, and the 3D. Two paths
/// that read the cell themselves are two answers to one question, and a column
/// with no stated ends has no base numbers for a footing to take - so the paths
/// that forgot it got no footing at all, silently.
///
/// Null when the project holds no end case, and null is not a default: the
/// column design refuses by name, and so does the footing that stands on it.
ColumnEndCase? columnEndCaseOf(Project? p) {
  final int? n = p?.maybeNumber('model', 'columnEndCase')?.round();
  if (n == null) return null;
  for (final ColumnEndCase c in ColumnEndCase.values) {
    if (c.number == n) return c;
  }
  return null;
}

/// The general route, printed beside the two tables on p.6-44 of ECP 203/2025
/// under cl 6-4-5-1, read off the page on 29 Dec 2026:
///
/// **Braced buildings**, H_e is the smaller of:
///
///   H_e = H_o [0.7  + 0.05 (α1 + α2)]  <= H_o   Eq [6-33a]
///   H_e = H_o [0.85 + 0.05 (αmin)]     <= H_o   Eq [6-33b]
///
/// **Unbraced buildings**, H_e is the smaller of:
///
///   H_e = H_o [1.0 + 0.15 (α1 + α2)]   >= H_o   Eq [6-34a]
///   H_e = H_o [2.0 + 0.3  (αmin)]      >= H_o   Eq [6-34b]
///
/// with **α from Eq [6-35]**: the sum of E_c I_c / H_o over the columns meeting
/// the joint, over the sum of E_c I_b / L_b over the beams. α1 is the bottom end
/// and α2 the top, and αmin is the smaller of the two.
///
/// **α = 10 at a column end connected to a base not designed for moment** -
/// p.6-45 item ب, which prints the symbol α and not Ω. The same page states the
/// range: 10 for a member pinned at the end, 1 for one fully fixed.
///
/// The two families are not interchangeable: 6-33 caps the ratio at 1 and 6-34
/// floors it at 1, and a braced equation applied to an unbraced column hands it
/// a shorter effective length than the page allows - the unsafe direction.
///
/// This route is what a column with a case-4 end is read from. The tables print
/// no cell for a case-4 bottom end, and a cantilever column used to be refused
/// outright: an engineer was told the column had no H0 and not what to do.
const double kAlphaBaseNotDesignedForMoment = 10;

/// alpha for a fully fixed end, the bottom of the page's range.
const double kAlphaFullyFixed = 1;

const String kEffectiveLengthGeneralBraced =
    'Eq 6-33a / 6-33b p.6-44, braced, the smaller of the two';
const String kEffectiveLengthGeneralUnbraced =
    'Eq 6-34a / 6-34b p.6-44, unbraced, the smaller of the two';

/// alpha at one end, from the end case the project states, or the reason there
/// is none.
///
/// The page prints the RANGE, not a value per case: cl 6-4-5-1 on p.6-44 (رقم
/// الصفحة ٤٤-٦), the sentence after Eq [6-35], keeps alpha between 1 «للعناصر
/// المثبتة تثبيتا كليا» and 10 «للعناصر المثبتة مفصليا». Putting a case on
/// one end of that range is this file's reading, not a printed cell: case 1 -
/// monolithic with beams at least as deep as the column, a moment-designed
/// footing counting here - is the most restrained end the page defines, so it
/// sits on the floor, alpha = 1; case 4 - nothing restraining the end - is the
/// least, so it sits on the cap, alpha = 10. The register carries the same row
/// in `docs/clause-readings.md` under 6-4-5-1, with the page. Cases 2 and 3 are joints
/// whose stiffness is Eq [6-35]'s ratio over the members meeting the joint, and
/// that ratio is the frame's: a number here would be a column designed on a
/// joint nobody measured, so they refuse until the engineer states alpha.
double? alphaForEndCase(ColumnEndCase? c, {double? stated}) {
  if (stated != null && stated > 0) {
    if (stated > kAlphaBaseNotDesignedForMoment) {
      return kAlphaBaseNotDesignedForMoment;
    }
    if (stated < kAlphaFullyFixed) return kAlphaFullyFixed;
    return stated;
  }
  // Case 1 is the most restrained end the page defines - a monolithic end on
  // beams or slabs at least as deep as the column, a footing designed for
  // moments counting here - so it sits at the bottom of the page's range, 1.
  // Case 4 is the other end of it: nothing restrains the end, and the page's
  // cap for a pinned end is 10.
  return switch (c) {
    ColumnEndCase.one => kAlphaFullyFixed,
    ColumnEndCase.four => kAlphaBaseNotDesignedForMoment,
    // Cases 2 and 3 are joints whose stiffness is Eq [6-35]'s ratio, and that
    // ratio is the frame's. A number here would be a joint nobody measured.
    _ => null,
  };
}

/// The general route of p.6-44, or the reason there is no ratio.
EffectiveLength effectiveLengthGeneral({
  required bool braced,
  required ColumnEndCase? top,
  required ColumnEndCase? bottom,
  double? alphaTop,
  double? alphaBottom,
}) {
  if (alphaTop == null || alphaBottom == null) {
    return EffectiveLength(
      refusalKey: kEffectiveLengthGeneralNoAlpha,
      topCase: top,
      bottomCase: bottom,
    );
  }
  final double amin = alphaTop < alphaBottom ? alphaTop : alphaBottom;
  final double a = braced
      ? 0.7 + 0.05 * (alphaTop + alphaBottom)
      : 1.0 + 0.15 * (alphaTop + alphaBottom);
  final double b = braced ? 0.85 + 0.05 * amin : 2.0 + 0.3 * amin;
  var ratio = a < b ? a : b;
  // Each equation carries its own bound: 6-33 is <= H_o, 6-34 is >= H_o.
  if (braced) {
    if (ratio > 1.0) ratio = 1.0;
  } else if (ratio < 1.0) {
    ratio = 1.0;
  }
  return EffectiveLength(
    ratio: ratio,
    source: braced
        ? kEffectiveLengthGeneralBraced
        : kEffectiveLengthGeneralUnbraced,
    topCase: top,
    bottomCase: bottom,
  );
}

const String kEffectiveLengthGeneralNoAlpha =
    'Eq 6-33a to 6-34b on p.6-44 need alpha at both ends - Eq 6-35, the joint '
    'stiffness - and nobody stated it. The tables print no cell for this pair '
    'of ends, so the column has no H0 until alpha is entered: a default alpha '
    'is a column designed on a joint nobody measured.';

/// A ratio of effective length to clear height, or the reason there is none.
class EffectiveLength {
  const EffectiveLength({
    this.ratio,
    this.source,
    this.refusalKey,
    this.refusalArgs = const <String>[],
    this.topCase,
    this.bottomCase,
    this.belowTable = false,
  });

  /// H0 / H, or null when the paper prints no ratio for this pair of ends.
  final double? ratio;

  /// The table the ratio was read from, in the engine's words.
  final String? source;

  /// Why there is no ratio, as a dictionary key the screen translates.
  final String? refusalKey;

  /// The values the refusal's slots take.
  final List<String> refusalArgs;

  final ColumnEndCase? topCase;
  final ColumnEndCase? bottomCase;

  /// True when the ratio was stated by hand and sits below the lowest cell of
  /// the table the building's bracing state would read. The design runs on the
  /// stated value - it is the engineer's, and the sheet carries it - and the
  /// row says so, because a number under the table is a decision to be seen and
  /// not a number to be discovered later.
  final bool belowTable;

  bool get ok => ratio != null;
}

/// The lowest ratio either table prints: table 6-1's 0.75 and table 6-2's 1.20.
///
/// Read off the maps rather than typed beside them, so a corrected cell moves
/// the mark with it.
double _lowest(Map<ColumnEndCase, Map<ColumnEndCase, double?>> t) {
  double? low;
  for (final row in t.values) {
    for (final v in row.values) {
      if (v == null) continue;
      if (low == null || v < low) low = v;
    }
  }
  return low ?? 0;
}

/// The sheet's own route: `Inputs!C106` states H0/H itself and `Inputs!C140`
/// says whether it came from the table or was entered.
///
/// The code prints the tables as the route for an ordinary building and the
/// general route (Eq 6-33/6-34) beside them; a factor the engineer states is
/// his, and the design runs on it. What the app does not do is stay silent when
/// the stated factor is below the table for the building's bracing state: it
/// designs on the value and marks the row, so the basis is visible on the page
/// and in the report.
EffectiveLength effectiveLengthManual({
  required double ke,
  required bool braced,
  ColumnEndCase? top,
  ColumnEndCase? bottom,
}) {  if (!ke.isFinite || ke <= 0) {
    return const EffectiveLength(refusalKey: kEffectiveLengthManualInvalid);
  }
  final double lowest = _lowest(braced ? _braced : _unbraced);
  return EffectiveLength(
    ratio: ke,
    source: kEffectiveLengthManual,
    belowTable: lowest > 0 && ke < lowest - 1e-9,
    topCase: top,
    bottomCase: bottom,
  );
}

/// The two tables, read by row (top end) and column (bottom end).
const Map<ColumnEndCase, Map<ColumnEndCase, double>> _braced = {
  ColumnEndCase.one: {
    ColumnEndCase.one: 0.75,
    ColumnEndCase.two: 0.80,
    ColumnEndCase.three: 0.90,
  },
  ColumnEndCase.two: {
    ColumnEndCase.one: 0.80,
    ColumnEndCase.two: 0.85,
    ColumnEndCase.three: 0.95,
  },
  ColumnEndCase.three: {
    ColumnEndCase.one: 0.90,
    ColumnEndCase.two: 0.95,
    ColumnEndCase.three: 1.00,
  },
};

/// Table 6-2. A null cell is a dash on the page: the pair has no ratio.
const Map<ColumnEndCase, Map<ColumnEndCase, double?>> _unbraced = {
  ColumnEndCase.one: {
    ColumnEndCase.one: 1.20,
    ColumnEndCase.two: 1.30,
    ColumnEndCase.three: 1.60,
  },
  ColumnEndCase.two: {
    ColumnEndCase.one: 1.30,
    ColumnEndCase.two: 1.50,
    ColumnEndCase.three: 1.80,
  },
  ColumnEndCase.three: {
    ColumnEndCase.one: 1.60,
    ColumnEndCase.two: 1.80,
    ColumnEndCase.three: null,
  },
  ColumnEndCase.four: {
    ColumnEndCase.one: 2.20,
    ColumnEndCase.two: null,
    ColumnEndCase.three: null,
  },
};

const String kEffectiveLengthUnstated =
    'The end condition at the top and at the bottom of the column are not '
    'declared, so the effective length H0 has no ratio to take: table 6-10-1-a '
    '(braced) and table 6-10-1-b (unbraced) on p.6-45 both read it from that '
    'pair, and no column is designed until the project states both.';

const String kEffectiveLengthBracingUnstated =
    'The bracing in {0} is not stated, so H0/H has no table to read: table '
    '6-10-1-a (braced) and table 6-10-1-b (unbraced) on p.6-45 both answer it, '
    'and neither is read on a guess. Answer the direction, or state the factor '
    'by hand.';

/// The sentence a direction earns when it IS stated braced and the five
/// conditions of cl 6-4-2 are not confirmed. The direction is not the missing
/// answer - the conditions are, and they are confirmed one row each on the
/// columns page. The sentence that named the direction sent the reader back to
/// a question he had already answered.
const String kEffectiveLengthBracingConditionsOne =
    'The bracing in {0} is stated braced, and the five conditions of cl 6-4-2 '
    '(p.6-41) are not confirmed: a direction is not read as braced until they '
    'are. Confirm them on the columns page, or state the factor by hand.';

/// The same sentence when both directions are stated braced: {0} and {1}.
const String kEffectiveLengthBracingConditionsBoth =
    'The bracing in {0} and {1} is stated braced, and the five conditions of '
    'cl 6-4-2 (p.6-41) are not confirmed: a direction is not read as braced '
    'until they are. Confirm them on the columns page, or state the factor by '
    'hand.';

const String kEffectiveLengthDash =
    '— no H0/H for this pair: table 6-10-1-b prints a dash for top end case '
    '{0} with bottom end case {1}, so the column is refused rather than '
    'designed on a ratio the paper does not print.';

const String kEffectiveLengthTopNotInTable =
    'Table 6-10-1-a (braced buildings) prints end cases 1 to 3 only, and this '
    'column states case 4 at its top end: the ratio is not in that table, so '
    'no H0 is taken from it.';

const String kEffectiveLengthBottomNotInTable =
    'Tables 6-10-1-a and 6-10-1-b both print the bottom end case as 1 to 3 only, '
    'and this column states case 4 at its bottom end: the ratio is not in '
    'either table, so no H0 is taken from it.';

const String kEffectiveLengthTableBraced = 'table 6-10-1-a, p.6-45 (braced)';
const String kEffectiveLengthTableUnbraced =
    'table 6-10-1-b, p.6-45 (unbraced)';

/// The lowest ratio the table for this bracing state prints, so a stated factor
/// can be compared with it without a second copy of the numbers.
double effectiveLengthLowest({required bool braced}) =>
    _lowest(braced ? _braced : _unbraced);

/// The source line a stated factor carries.
const String kEffectiveLengthManual = 'stated by hand (Inputs!C106)';

const String kEffectiveLengthManualInvalid =
    'The effective length factor stated for the columns is not a positive '
    'number, so no H0 is taken from it and no column is designed.';

/// The mark on a stated factor that sits below the table for this building.
///
/// {0} is the stated factor and {1} the lowest cell of the table the bracing
/// state reads. It is a mark and not a refusal: the design runs on the stated
/// value, and the sentence says what the value is being compared with.
const String kEffectiveLengthBelowTable =
    'ke = {0} is stated by hand. The lowest cell of {1} is {2}: the value is '
    'below the table for this building, so the column is designed on the '
    'stated factor and the basis of that number is to be reviewed. That number '
    'usually comes from a frame analysis: the table is a simplification and the '
    'analysis is the sharper one, so the stated factor has to arrive with the '
    'analysis that produced it.';

/// The ratio H0/H for one column, or the reason there is none.
///
/// A building whose bracing is unknown is read from table 6-2: the tighter of
/// the two tables is the unbraced one, and an unknown building limited as
/// unbraced is designed heavier, never lighter.
EffectiveLength effectiveLengthRatio({
  required bool braced,
  required ColumnEndCase? top,
  required ColumnEndCase? bottom,
}) {
  if (top == null || bottom == null) {
    return EffectiveLength(
      refusalKey: kEffectiveLengthUnstated,
      topCase: top,
      bottomCase: bottom,
    );
  }
  if (bottom == ColumnEndCase.four) {
    return EffectiveLength(
      refusalKey: kEffectiveLengthBottomNotInTable,
      topCase: top,
      bottomCase: bottom,
    );
  }
  if (braced) {
    final row = _braced[top];
    if (row == null) {
      return EffectiveLength(
        refusalKey: kEffectiveLengthTopNotInTable,
        topCase: top,
        bottomCase: bottom,
      );
    }
    final r = row[bottom];
    if (r == null) {
      return EffectiveLength(
        refusalKey: kEffectiveLengthDash,
        refusalArgs: ['${top.number}', '${bottom.number}'],
        topCase: top,
        bottomCase: bottom,
      );
    }
    return EffectiveLength(
      ratio: r,
      source: kEffectiveLengthTableBraced,
      topCase: top,
      bottomCase: bottom,
    );
  }
  final r = _unbraced[top]?[bottom];
  if (r == null) {
    return EffectiveLength(
      refusalKey: kEffectiveLengthDash,
      refusalArgs: ['${top.number}', '${bottom.number}'],
      topCase: top,
      bottomCase: bottom,
    );
  }
  return EffectiveLength(
    ratio: r,
    source: kEffectiveLengthTableUnbraced,
    topCase: top,
    bottomCase: bottom,
  );
}

/// The convergence row's sentence, as a dictionary key and its slots.
///
/// The row printed a finished English sentence built in the engine
/// (`noteText: g.convergenceCheck`), which is one language inside another on an
/// Arabic page - the same defect the ke mark had. It appears in the worst
/// moment the user has: when the size did not settle, so the one sentence that
/// explains it was the one he could not read.
const String kConvergenceNotSettled =
    'REVIEW: the column section was still being enlarged when the sizing '
    'stopped, after {0} attempts, so the load on it is short by its own last '
    'increment of self weight and this row is not a design';

const String kConvergenceShortfall =
    'REVIEW: the column section does not meet its own demand at the size it '
    'reached: {0} mm short';

/// Eq [6-35] at one joint: the stiffness of the columns that meet it over the
/// stiffness of the beams that meet it.
///
///   α = Σ (E_c I_c / H_o) / Σ (E_c I_b / L_b)
///
/// The joint's own ratio, not a number read off an end-case table: the tables
/// are a substitute for a joint nobody measured, and the model holds the two
/// sections and the two lengths the ratio is made of.
///
/// E_c cancels when the two sides are one concrete, which is what a building
/// with one fcu is; the caller passes the ratio of the two moduli as [ecRatio]
/// (1.0 for one concrete) rather than leaving it out silently, so a building
/// whose beams are another grade says so.
///
/// Null when no beam meets the joint: the ratio's denominator is zero, the end
/// is as free as the page's cap allows, and a joint with nothing framing into
/// it is not a stiffness the paper can express - the caller takes the cap, not
/// an infinity that prints as one.
double? alphaAtJoint({
  required double columnInertiaMm4,
  required double columnHeightMm,
  required List<BeamAtJoint> beams,
  double ecRatio = 1.0,
  bool columnDesignedForMoment = true,
}) {
  if (columnInertiaMm4 <= 0 || columnHeightMm <= 0) return null;
  if (!columnDesignedForMoment) return kAlphaBaseNotDesignedForMoment;
  double beamStiffness = 0;
  for (final BeamAtJoint b in beams) {
    if (b.inertiaMm4 <= 0 || b.spanMm <= 0) continue;
    beamStiffness += b.inertiaMm4 / b.spanMm;
  }
  if (beamStiffness <= 0) return null;
  final double alpha =
      (columnInertiaMm4 / columnHeightMm) / (beamStiffness * ecRatio);
  if (!alpha.isFinite || alpha <= 0) return null;
  // The page bounds the ratio 1..10: fully fixed at one end, pinned at the
  // other. A ratio outside that is the page's number at the boundary, and the
  // caller reads the bound rather than a value the code invented.
  if (alpha < kAlphaFullyFixed) return kAlphaFullyFixed;
  if (alpha > kAlphaBaseNotDesignedForMoment) {
    return kAlphaBaseNotDesignedForMoment;
  }
  return alpha;
}

/// One beam framing into a joint, as Eq [6-35] needs it: its own I and its own
/// span, in mm and mm4.
class BeamAtJoint {
  const BeamAtJoint({required this.inertiaMm4, required this.spanMm});
  final double inertiaMm4;
  final double spanMm;
}
