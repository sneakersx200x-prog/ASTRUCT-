// ---------------------------------------------------------------------------
// The two-way coefficient tables of ECP 203-2025 chapter 6, as printed.
//
// The moment shares alpha and beta were computed from Eq [6-8] here:
//
//     alpha = 0.5 r - 0.15        beta = 0.35 / r^2
//
// That equation is printed on p.6-8 underneath table (6-1), and it is the
// definition behind the table's numbers - but it is not the source the clause
// names. The clause says the table's values are the ones used, and the two do
// not agree everywhere:
//
// The row below is the **beta** row (the long direction), not alpha: the page
// prints alpha on the line above it, 0.35 to 0.85 rising with r. Read on the
// page itself, table (6-1), printed p.6-8 = PDF 199:
//
//   r        1.0    1.1    1.2    1.3    1.4    1.5    1.6    1.7    1.8    1.9    2.0
//   alpha    0.35   0.40   0.45   0.50   0.55   0.60   0.65   0.70   0.75   0.80   0.85
//   beta     0.35   0.29   0.25   0.21   0.18   0.16   0.14   0.12   0.11   0.09   0.08
//   Eq 6-8   -      0.289  0.243  0.207  0.179  0.156  0.137  0.121  0.108  0.097  0.0875
//
// So the printed beta is up to 2.9 per cent above Eq [6-8] in the middle of the
// range, and the equation is 7 to 9 per cent above the table at the top, where
// the moment is smallest. Reading the table therefore lowers the moment at
// r >= 1.9: that is matching the printed code, not a safety margin given up.
// Eq [6-8] gives alpha = 0.5 r - 0.15, which is the printed alpha row exactly
// at every column. The two tables are NOT the same on alpha: (6-1) at r = 1.2
// gives 0.45 and (6-2-b) gives 0.672, which is the whole point of the clause
// sending a heavy live load to the second one.
//
// Table (6-1), p.6-8 - solid slabs cast monolithically with beams, live load
// 5 kN/m2 or less. Read off the page right to left, listed here at the printed r.
//
// Table (6-2-b), p.6-15 - ribbed slabs with an incomplete compression flange,
// alpha + beta = 1 at every column. The paragraph on p.6-9 sends a solid slab
// with a live load above 5 kN/m2 to "table (6-3)", and the table printed on
// p.6-15 under that same wording is numbered (6-2-b): the printed reference and
// the printed table number do not agree, and the values below are the printed
// table's. Its own printed title names ribbed slabs with an incomplete flange,
// which is narrower than the solid slab the paragraph sends there - the screen
// says so on the row rather than letting the number look like it belongs.
// ---------------------------------------------------------------------------
library;

/// Which printed table the shares came from.
enum TwoWayCoefficientTable {
  /// Table (6-1), p.6-8: solid slab cast with beams, live load 5 kN/m2 or less.
  table61,

  /// Table (6-2-b), p.6-15: the heavy live load route of the p.6-9 paragraph.
  table62b,
}

/// The printed ratios, in the order the columns are printed.
const List<double> kTwoWayPrintedRatios = <double>[
  1.0,
  1.1,
  1.2,
  1.3,
  1.4,
  1.5,
  1.6,
  1.7,
  1.8,
  1.9,
  2.0,
];

/// Table (6-1), p.6-8, alpha row.
const List<double> kTable61Alpha = <double>[
  0.35,
  0.40,
  0.45,
  0.50,
  0.55,
  0.60,
  0.65,
  0.70,
  0.75,
  0.80,
  0.85,
];

/// Table (6-1), p.6-8, beta row.
const List<double> kTable61Beta = <double>[
  0.35,
  0.29,
  0.25,
  0.21,
  0.18,
  0.16,
  0.14,
  0.12,
  0.11,
  0.09,
  0.08,
];

/// Table (6-2-b), p.6-15, alpha row.
const List<double> kTable62bAlpha = <double>[
  0.500,
  0.595,
  0.672,
  0.742,
  0.797,
  0.834,
  0.867,
  0.893,
  0.914,
  0.928,
  0.941,
];

/// Table (6-2-b), p.6-15, beta row.
const List<double> kTable62bBeta = <double>[
  0.500,
  0.405,
  0.328,
  0.258,
  0.203,
  0.166,
  0.133,
  0.107,
  0.086,
  0.072,
  0.059,
];

/// The live load above which the clause stops pointing at table (6-1), kN/m2.
/// The comparison is inclusive: 5 kN/m2 itself is still table (6-1), because
/// the printed sentence says "does not exceed 5" and the next one says
/// "exceeds 5".
const double kTwoWayHeavyLiveKnm2 = 5.0;

/// alpha and beta for one panel, and the table they were read from.
class TwoWayCodeCoefficients {
  const TwoWayCodeCoefficients({
    required this.table,
    required this.alpha,
    required this.beta,
  });

  final TwoWayCoefficientTable table;
  final double alpha;
  final double beta;

  /// The printed table this route used, by its number, for a row to print.
  String get tableNumber =>
      table == TwoWayCoefficientTable.table61 ? '6-1' : '6-2-b';
}

/// One row of a printed table at [ratio], linearly between the printed columns
/// and held flat outside the printed range - the page prints no value there,
/// and extrapolating a coefficient past its last column is inventing one.
double interpolatePrintedRow(List<double> row, double ratio) {
  assert(row.length == kTwoWayPrintedRatios.length);
  final r = kTwoWayPrintedRatios;
  if (ratio <= r.first) return row.first;
  if (ratio >= r.last) return row.last;
  for (var i = 0; i < r.length - 1; i++) {
    if (ratio <= r[i + 1]) {
      final w = (ratio - r[i]) / (r[i + 1] - r[i]);
      return row[i] + w * (row[i + 1] - row[i]);
    }
  }
  return row.last;
}

/// The table the clause points at for this live load.
TwoWayCoefficientTable twoWayCoefficientTableFor(double liveLoadKnm2) =>
    liveLoadKnm2 <= kTwoWayHeavyLiveKnm2
    ? TwoWayCoefficientTable.table61
    : TwoWayCoefficientTable.table62b;

/// alpha and beta from the printed table the clause names.
TwoWayCodeCoefficients twoWayCodeCoefficients({
  required double ratio,
  required double liveLoadKnm2,
}) {
  final table = twoWayCoefficientTableFor(liveLoadKnm2);
  final alpha = table == TwoWayCoefficientTable.table61
      ? kTable61Alpha
      : kTable62bAlpha;
  final beta = table == TwoWayCoefficientTable.table61
      ? kTable61Beta
      : kTable62bBeta;
  return TwoWayCodeCoefficients(
    table: table,
    alpha: interpolatePrintedRow(alpha, ratio),
    beta: interpolatePrintedRow(beta, ratio),
  );
}
