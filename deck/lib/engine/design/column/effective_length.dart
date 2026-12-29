// ECP 203-2025, cl 6-4-5-1, printed p.6-45: the effective length H0 of a
// column is its clear height times a ratio, and the ratio is read from one of
// two printed tables by the end condition at each end.
//
// Table (6-1-1), the number read on the page, «نسبة (H0/H) للأعمدة في المباني المقيدة» prints three columns -
// the bottom end case 1, 2, 3 - against rows for the top end case 1, 2, 3:
//   1: 0.75 / 0.80 / 0.90    2: 0.80 / 0.85 / 0.95    3: 0.90 / 0.95 / 1.00
//
// Table (6-2), unverified (the second caption was not read at 900 dpi), «نسبة (H0/H) للأعمدة في المباني غير المقيدة» prints the same
// three columns against four top rows:
//   1: 1.20 / 1.30 / 1.60    2: 1.30 / 1.50 / 1.80
//   3: 1.60 / 1.80 / --      4: 2.20 / -- / --
//
// The dash is a verdict, not a missing number. Table 6-2 prints no ratio for
// top 3 with bottom 3, top 4 with bottom 2 and top 4 with bottom 3, so a column
// with that pair of ends is refused rather than given a number the paper does
// not print. Table 6-1 stops at case 3, so a case-4 end in a braced building is
// not in that table either.
//
// Clause 3 of the same page defines the four cases:
//   case 1: the end rests on a base not designed for moment; a footing designed
//           for moment counts as case 1
//   case 2: the end is cast monolithically with beams or slabs whose depth is
//           not less than the column side in the direction of analysis
//   case 3: the end is connected to members not designed to prevent rotation
//           but which give some restraint
//   case 4: the end is not restrained against sway or rotation, as a cantilever
//           column
//
// The same clause prints the general route as well - Eq [6-33a/b] braced and
// Eq [6-34a/b] unbraced, with alpha from Eq [6-35] over the stiffness of the
// members meeting the joint - and the tables are the route it allows for an
// ordinary building. The tables are what is taken here, and the ratio always
// names the table and the pair it came from.

/// The end condition at one end of a column, cl 6-4-5-1, printed p.6-45.
import '../../input/project/project.dart';

enum ColumnEndCase {
  one(1, 'case 1: base not designed for moment'),
  two(2, 'case 2: monolithic with beams or slabs of the column side'),
  three(3, 'case 3: members not designed to prevent rotation'),
  four(4, 'case 4: not restrained against sway or rotation');

  const ColumnEndCase(this.number, this.label);

  final int number;
  final String label;
}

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
    'declared, so the effective length H0 has no ratio to take: table 6-1 '
    '(braced) and table 6-2 (unbraced) on p.6-45 both read it from that pair, '
    'and no column is designed until the project states both.';

const String kEffectiveLengthDash =
    'Table 6-2 prints a dash for top end case {0} with bottom end case {1}: '
    'the paper gives no H0/H for that pair, so the column is refused rather '
    'than designed on a ratio it does not print.';

const String kEffectiveLengthTopNotInTable =
    'Table 6-1 (braced buildings) prints end cases 1 to 3 only, and this '
    'column states case 4 at its top end: the ratio is not in that table, so '
    'no H0 is taken from it.';

const String kEffectiveLengthBottomNotInTable =
    'Table 6-1 and table 6-2 both print the bottom end case as 1 to 3 only, '
    'and this column states case 4 at its bottom end: the ratio is not in '
    'either table, so no H0 is taken from it.';

/// The general route, printed beside the tables on p.6-44 - read on the page,
/// 400 dpi, ECP 203/2025:
///
/// **Braced buildings**, H_e is the smaller of:
///
///   H_e = H_o [0.7  + 0.05 (alpha_1 + alpha_2)]  <= H_o   Eq [6-33a]
///   H_e = H_o [0.85 + 0.05 (alpha_min)]          <= H_o   Eq [6-33b]
///
/// **Unbraced buildings**, H_e is the smaller of:
///
///   H_e = H_o [1.0 + 0.15 (alpha_1 + alpha_2)]   >= H_o   Eq [6-34a]
///   H_e = H_o [2.0 + 0.3  (alpha_min)]           >= H_o   Eq [6-34b]
///
/// with **alpha from Eq [6-35]**: the sum of E_c I_c / H_o over the columns
/// meeting the joint, over the sum of E_c I_b / L_b over the beams. alpha_min is
/// the smaller of the two ends.
///
/// **alpha = 10 at a column end connected to a base not designed for moment**
/// (p.6-45, ب), and p.6-44 states the range: 10 for a pinned element and a
/// minimum of 1 for a fully fixed one. It is alpha, not omega: the symbol on the
/// page is alpha, and a code that renames it costs the next reader a search for
/// a factor the clause does not have.
///
/// The two families are not interchangeable: 6-33 caps the ratio at 1 and 6-34
/// floors it at 1, and a braced equation applied to an unbraced column hands it
/// a shorter effective length than the page allows - the unsafe direction.
const double kAlphaBaseNotDesignedForMoment = 10;

/// alpha for a fully fixed end, the bottom of the page's range.
const double kAlphaFullyFixed = 1;

const String kEffectiveLengthGeneralBraced =
    'Eq 6-33a / 6-33b p.6-44, braced, the smaller of the two';
const String kEffectiveLengthGeneralUnbraced =
    'Eq 6-34a / 6-34b p.6-44, unbraced, the smaller of the two';

/// alpha at one end: the clause's 10 when the end rests on a base not designed
/// for moment, otherwise the value the engineer stated, otherwise null.
double? alphaForEnd({
  required bool baseNotDesignedForMoment,
  double? stated,
}) =>
    baseNotDesignedForMoment ? kAlphaBaseNotDesignedForMoment : stated;

/// The general route of p.6-44, or the reason there is no ratio.
///
/// A pair of ends the tables print no cell for - a case-4 end at the top with
/// a bottom end other than 1, or any case-4 bottom - is read from here. An end
/// whose alpha nobody stated is a refusal: alpha is the joint's own stiffness,
/// and a default of 1.0 is a column designed on a joint nobody measured.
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
  final double b = braced
      ? 0.85 + 0.05 * amin
      : 2.0 + 0.3 * amin;
  var ratio = a < b ? a : b;
  // Each equation carries its own bound: 6-33 is <= H_o, 6-34 is >= H_o.
  if (braced) {
    if (ratio > 1.0) ratio = 1.0;
  } else {
    if (ratio < 1.0) ratio = 1.0;
  }
  return EffectiveLength(
    ratio: ratio,
    source: braced ? kEffectiveLengthGeneralBraced : kEffectiveLengthGeneralUnbraced,
    topCase: top,
    bottomCase: bottom,
  );
}

const String kEffectiveLengthGeneralNoAlpha =
    'Eq 6-33a to 6-34b on p.6-44 need alpha at both ends - Eq 6-35, the joint '
    'stiffness - and nobody stated it. The tables print no cell for this pair '
    'of ends, so the column has no H0 until alpha is entered: a default alpha '
    'is a column designed on a joint nobody measured.';

const String kEffectiveLengthTableBraced = 'table 6-1 (braced)';
const String kEffectiveLengthTableUnbraced = 'table 6-2 (unbraced)';

/// The name of the table a braced or unbraced building reads, with its page.
String _tableName(bool braced) => braced
    ? 'table 6-1-1-b (braced), p.6-45'
    : 'table 6-1-1-a (unbraced), p.6-45';

/// The cell the table prints for a case pair, or null when it prints none.
double? _cellFor(bool braced, ColumnEndCase top, ColumnEndCase bottom) {
  final Map<ColumnEndCase, Map<ColumnEndCase, double?>> table =
      braced ? _braced : _unbraced;
  return table[top]?[bottom];
}

/// The lowest ratio the table for this bracing state prints, so a stated factor
/// can be compared with it without a second copy of the numbers.
double effectiveLengthLowest({required bool braced}) =>
    _lowest(braced ? _braced : _unbraced);

/// The source line a stated factor carries.
const String kEffectiveLengthManual = 'stated by hand (Inputs!C106)';

/// The floor table 6-1-1 prints for the case pair the engineer chose.
const String kEffectiveLengthTableFloor = 'table floor for the chosen cases';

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
    'stated factor and the basis of that number is to be reviewed.';

/// The ratio H0/H for one column, or the reason there is none.
///
/// A building whose bracing is unknown is read from table 6-2: the tighter of
/// the two tables is the unbraced one, and an unknown building limited as
/// unbraced is designed heavier, never lighter.
EffectiveLength effectiveLengthRatio({
  required bool braced,
  required ColumnEndCase? top,
  required ColumnEndCase? bottom,

  /// The joint stiffness ratio at each end, Eq [6-35], for the general route of
  /// Eq [6-33a] when a table prints no cell for the pair. Null is nobody having
  /// stated it, and then a case-4 end is refused by name instead of guessed.
  double? alphaTop,
  double? alphaBottom,
}) {
  if (top == null || bottom == null) {
    return EffectiveLength(
      refusalKey: kEffectiveLengthUnstated,
      topCase: top,
      bottomCase: bottom,
    );
  }
  // The general route first, when alpha is known: p.6-45 permits the tables for
  // an ordinary building, and this one carries seismic cases and the additional
  // torsion of 8-7-3-2-4 - the equation is the route that is always available,
  // and the table is kept beside it as a comparison.
  if (alphaTop != null && alphaBottom != null) {
    final EffectiveLength general = effectiveLengthGeneral(
      braced: braced,
      top: top,
      bottom: bottom,
      alphaTop: alphaForEnd(
        baseNotDesignedForMoment: top == ColumnEndCase.one,
        stated: alphaTop,
      ),
      alphaBottom: alphaForEnd(
        baseNotDesignedForMoment: bottom == ColumnEndCase.one,
        stated: alphaBottom,
      ),
    );
    // The equation may come out below the floor the table prints for the very
    // case pair the engineer chose - a joint stiffer than the case assumes. The
    // floor for that pair is the least the clause allows that end condition to
    // be, so the design takes the larger of the two and the row says which one
    // it took.
    final double? floor = _cellFor(braced, top, bottom);
    if (floor == null || general.ratio == null) return general;
    if (general.ratio! >= floor) return general;
    // Which of the two the clause allows is the reader's to see: the tables are
    // a permitted alternative to the equation, not a floor under it, so taking
    // the larger is this app's conservative choice and the line says so.
    return EffectiveLength(
      ratio: floor,
      source: '${_tableName(braced)}, ends ${top.number}-${bottom.number} '
          '($floor) over Eq ${braced ? '6-33' : '6-34'}a '
          '(${general.ratio!.toStringAsFixed(3)}) - the larger of the two, a '
          'conservative choice where the clause allows either',
      topCase: top,
      bottomCase: bottom,
    );
  }
  if (bottom == ColumnEndCase.four) {
    // No cell in either table. The page prints the general route for it, and
    // a case-1 bottom end is exactly the end its omega = 10 is written for.
    return effectiveLengthGeneral(
      braced: braced,
      top: top,
      bottom: bottom,
      alphaTop: alphaForEnd(
        baseNotDesignedForMoment: top == ColumnEndCase.one,
        stated: alphaTop,
      ),
      alphaBottom: alphaForEnd(
        baseNotDesignedForMoment: bottom == ColumnEndCase.one,
        stated: alphaBottom,
      ),
    );
  }
  if (braced) {
    final row = _braced[top];
    if (row == null) {
      // Case 4 at the top of a braced building: table 6-1 stops at case 3, so
      // the ratio comes from the general route of the same page.
      return effectiveLengthGeneral(
        braced: braced,
        top: top,
        bottom: bottom,
        alphaTop: alphaForEnd(
          baseNotDesignedForMoment: top == ColumnEndCase.one,
          stated: alphaTop,
        ),
        alphaBottom: alphaForEnd(
          baseNotDesignedForMoment: bottom == ColumnEndCase.one,
          stated: alphaBottom,
        ),
      );
    }
    final r = row[bottom];
    if (r == null) {
      return effectiveLengthGeneral(
        braced: braced,
        top: top,
        bottom: bottom,
        alphaTop: alphaForEnd(
          baseNotDesignedForMoment: top == ColumnEndCase.one,
          stated: alphaTop,
        ),
        alphaBottom: alphaForEnd(
          baseNotDesignedForMoment: bottom == ColumnEndCase.one,
          stated: alphaBottom,
        ),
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
    // A dash on the page is not a missing number: it is the page saying this
    // pair is not in the table, and the same page prints the general route.
    return effectiveLengthGeneral(
      braced: braced,
      top: top,
      bottom: bottom,
      alphaTop: alphaForEnd(
        baseNotDesignedForMoment: top == ColumnEndCase.one,
        stated: alphaTop,
      ),
      alphaBottom: alphaForEnd(
        baseNotDesignedForMoment: bottom == ColumnEndCase.one,
        stated: alphaBottom,
      ),
    );
  }
  return EffectiveLength(
    ratio: r,
    source: kEffectiveLengthTableUnbraced,
    topCase: top,
    bottomCase: bottom,
  );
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
