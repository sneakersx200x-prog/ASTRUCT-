// Table (6-1) on printed p.6-8 (PDF 199, footer ٨-٦), read at 400 dpi.
//
// The table prints ONE alpha and ONE beta per ratio r, not a coefficient per
// continuity case:
//
//   r    1.0   1.1   1.2   1.3   1.4   1.5   1.6   1.7   1.8   1.9   2.0
//   a   0.35  0.40  0.45  0.50  0.55  0.60  0.65  0.70  0.75  0.80  0.85
//   b   0.35  0.29  0.25  0.21  0.18  0.16  0.14  0.12  0.11  0.09  0.08
//
// and Eq [6-8] gives the same two in closed form: a = 0.5 r - 0.15,
// b = 0.35 / r^2. The two do not agree exactly: at r = 1.2 the printed beta is
// 0.25 and Eq [6-8] gives 0.35 / 1.44 = 0.2431, a difference of 2.8 % on the
// long-direction moment. The printed row is used inside the printed range
// (1.0 to 2.0) and Eq [6-8] only outside it, because the row is what the page
// states and the equation is its approximation. The continuity enters through
// the DIVISOR of Eqs [6-7a..c]:
//
//   simply supported in the direction    M = +a w a^2 / 8    [6-7a]
//   continuous at one end                M = ± a w a^2 / 10   [6-7b]
//   continuous at both ends              M = ± a w a^2 / 12   [6-7c]
//
// The ± is the code's: the same magnitude is the sagging moment at mid-span and
// the hogging moment over the support the slab runs over. That is where a
// support moment comes from in this method - there is no separate negative
// coefficient, and a table of nine cases with a negative column is a different
// table (its source was never identified, and its interior case printed zero,
// which is how an interior panel came to have no top steel at all).

/// The ratios the table prints, in order.
const List<double> kTwoWayAlphaBetaRatios = <double>[
  1.0, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8, 1.9, 2.0,
];

/// alpha, the short-direction coefficient, per ratio.
const List<double> kTwoWayAlpha = <double>[
  0.35, 0.40, 0.45, 0.50, 0.55, 0.60, 0.65, 0.70, 0.75, 0.80, 0.85,
];

/// beta, the long-direction coefficient, per ratio.
const List<double> kTwoWayBeta = <double>[
  0.35, 0.29, 0.25, 0.21, 0.18, 0.16, 0.14, 0.12, 0.11, 0.09, 0.08,
];

/// The divisor Eq [6-7] gives a span, by how many of its two ends are
/// continuous. 0 and 1 continuous: 8 and 10; both: 12.
double twoWayDivisor(int continuousEnds) => switch (continuousEnds.clamp(0, 2)) {
  0 => 8,
  1 => 10,
  _ => 12,
};

/// alpha at a ratio, from the table. Beyond the printed range the table's own
/// Eq [6-8] is used, and the caller is told which one answered.
({double value, String source}) twoWayAlphaFor(double ratio) {
  final double r = ratio < 1 ? 1.0 : ratio;
  for (int i = 0; i < kTwoWayAlphaBetaRatios.length; i++) {
    if ((kTwoWayAlphaBetaRatios[i] - r).abs() < 1e-9) {
      return (value: kTwoWayAlpha[i], source: 'table 6-1, p.6-8');
    }
  }
  if (r <= kTwoWayAlphaBetaRatios.last) {
    // Interpolate between the printed rows: the page prints eleven of them and
    // a span ratio can land between two.
    for (int i = 0; i < kTwoWayAlphaBetaRatios.length - 1; i++) {
      final double lo = kTwoWayAlphaBetaRatios[i];
      final double hi = kTwoWayAlphaBetaRatios[i + 1];
      if (r > lo && r < hi) {
        final double w = (r - lo) / (hi - lo);
        return (
          value: kTwoWayAlpha[i] + w * (kTwoWayAlpha[i + 1] - kTwoWayAlpha[i]),
          source: 'table 6-1, p.6-8, between ${lo.toStringAsFixed(1)} and '
              '${hi.toStringAsFixed(1)}',
        );
      }
    }
  }
  return (value: 0.5 * r - 0.15, source: 'Eq [6-8], p.6-8');
}

/// beta at a ratio, from the table, on the same terms.
({double value, String source}) twoWayBetaFor(double ratio) {
  final double r = ratio < 1 ? 1.0 : ratio;
  for (int i = 0; i < kTwoWayAlphaBetaRatios.length; i++) {
    if ((kTwoWayAlphaBetaRatios[i] - r).abs() < 1e-9) {
      return (value: kTwoWayBeta[i], source: 'table 6-1, p.6-8');
    }
  }
  if (r <= kTwoWayAlphaBetaRatios.last) {
    for (int i = 0; i < kTwoWayAlphaBetaRatios.length - 1; i++) {
      final double lo = kTwoWayAlphaBetaRatios[i];
      final double hi = kTwoWayAlphaBetaRatios[i + 1];
      if (r > lo && r < hi) {
        final double w = (r - lo) / (hi - lo);
        return (
          value: kTwoWayBeta[i] + w * (kTwoWayBeta[i + 1] - kTwoWayBeta[i]),
          source: 'table 6-1, p.6-8, between ${lo.toStringAsFixed(1)} and '
              '${hi.toStringAsFixed(1)}',
        );
      }
    }
  }
  return (value: 0.35 / (r * r), source: 'Eq [6-8], p.6-8');
}
