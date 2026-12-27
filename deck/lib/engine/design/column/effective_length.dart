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

  bool get ok => ratio != null;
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

const String kEffectiveLengthTableBraced = 'table 6-1 (braced)';
const String kEffectiveLengthTableUnbraced = 'table 6-2 (unbraced)';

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
