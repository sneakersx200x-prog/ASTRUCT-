/// The scales a plate may be drawn at.
library;

/// The scale a sheet prints when it is not drawn to one.
///
/// A schedule, a notes page, a key plan: its geometry is printed millimetres
/// and there is no model length behind it to divide. Printing a scale on it is a
/// claim about a drawing that does not exist.
const String kNotToScale = 'NOT TO SCALE';

/// A standard scale, held as its denominator: 25 is 1:25.
///
/// The list is fixed. A plate is drawn at one of these and never at the ratio a
/// fit happened to produce, because a drawing at 1:37.4 is a drawing a man
/// scales with a rule and builds wrong.
class SheetScale {
  const SheetScale._();

  /// The chain a shop drawing is drawn at: a detail takes 1:5, an element
  /// 1:10 to 1:25, a general arrangement 1:50 or 1:100.
  static const List<double> denominators = <double>[
    5,
    10,
    20,
    25,
    50,
    100,
    200,
  ];

  static bool isStandard(double d) =>
      denominators.any((a) => (a - d).abs() < 1e-9);

  /// The label the sheet prints, `1:25`.
  static String label(double denominator) {
    final d = denominator;
    final text = d == d.roundToDouble()
        ? d.toStringAsFixed(0)
        : d.toStringAsFixed(1);
    return '1:$text';
  }

  /// The first standard scale, from the largest drawing down, at which [modelMm]
  /// prints at least [printedMm] tall. Null when even 1:200 does not reach it.
  static double? firstMeetingText(double modelMm, double printedMm) {
    for (final d in denominators) {
      if (modelMm / d >= printedMm - 1e-9) return d;
    }
    return null;
  }

  /// The largest drawing (smallest denominator) that puts [modelW] x [modelH]
  /// inside [paperW] x [paperH]. Null when none does.
  static double? firstFitting(double modelW, double modelH, double paperW,
      double paperH) {
    for (final d in denominators) {
      if (modelW / d <= paperW + 1e-9 && modelH / d <= paperH + 1e-9) return d;
    }
    return null;
  }
}
