// ECP 203-2025, cl 6-4-5-1, printed p.6-45: the effective length H0 of a
// column is its clear height times a ratio, and the ratio is read from one of
// two printed tables by the end condition at each end.
//
// The printed tables are جدول (٦-١٠-١-أ) «نسبة (H0/H) للأعمدة في المباني
// المقيدة» and جدول (٦-١٠-١-ب) «نسبة (H0/H) للأعمدة في المباني غير المقيدة»,
// both on ص.٦-٤٥ (PDF 236), under cl 6-4-5-1 point 3. The app used to call them
// table 6-1 and table 6-2 and carried the unbraced one as "unverified, the
// second caption was not read at 900 dpi". Both tables were read off the page
// on 29 Dec 2026 at 300 dpi, and all eighteen cells and all five dashes below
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
//   case 1: the end rests on a base NOT designed to resist moments
//   case 2: the end is cast monolithically with beams or slabs whose depth is
//           not less than the column side in the direction of analysis - and
//           the page adds that an end on footings counts as THIS case when the
//           footings are designed to carry moments
//   case 3: the end is connected to members not designed to prevent rotation
//           but which give some restraint
//   case 4: the end is not restrained against sway or rotation, as a cantilever
//           column
//
// The footing sentence was carried the wrong way round here - "a footing
// designed for moment counts as case 1" - and it is case 2 on the page. The
// difference is a cell: a column on a moment-designed footing reads (2,1), not
// (1,1), which is 1.30 instead of 1.20 unbraced and 0.80 instead of 0.75
// braced.
//
// The same clause prints the general route as well - Eq [6-33a/b] braced and
// Eq [6-34a/b] unbraced, with alpha from Eq [6-35] over the stiffness of the
// members meeting the joint - and the tables are the route it allows for an
// ordinary building. The tables are what is taken here, and the ratio always
// names the table and the pair it came from.
import '../../input/project/project.dart';


/// The end condition at one end of a column, cl 6-4-5-1, printed p.6-45.
enum ColumnEndCase {
  one(1, 'case 1: base not designed to resist moments'),
  two(
    2,
    'case 2: monolithic with beams or slabs at least the column side deep; '
        'a footing designed for moments counts here',
  ),
  three(3, 'case 3: members not designed to prevent rotation'),
  four(4, 'case 4: not restrained against sway or rotation');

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
    'declared, so the effective length H0 has no ratio to take: جدول '
    '(٦-١٠-١-أ) (braced) and جدول (٦-١٠-١-ب) (unbraced) on p.6-45 both read it '
    'from that pair, and no column is designed until the project states both.';

const String kEffectiveLengthDash =
    'جدول (٦-١٠-١-ب) ص.٦-٤٥ prints a dash for top end case {0} with bottom end '
    'case {1}: the paper gives no H0/H for that pair, so the column is refused '
    'rather than designed on a ratio it does not print.';

const String kEffectiveLengthTopNotInTable =
    'جدول (٦-١٠-١-أ) (braced buildings) prints end cases 1 to 3 only, and this '
    'column states case 4 at its top end: the ratio is not in that table, so '
    'no H0 is taken from it.';

const String kEffectiveLengthBottomNotInTable =
    'جدول (٦-١٠-١-أ) and جدول (٦-١٠-١-ب) both print the bottom end case as 1 to 3 only, '
    'and this column states case 4 at its bottom end: the ratio is not in '
    'either table, so no H0 is taken from it.';

const String kEffectiveLengthTableBraced =
    'جدول (٦-١٠-١-أ) ص.٦-٤٥ (braced)';
const String kEffectiveLengthTableUnbraced =
    'جدول (٦-١٠-١-ب) ص.٦-٤٥ (unbraced)';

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
