import 'cut_plan.dart';

/// One line of the bar bending schedule.
class BbsRow {
  const BbsRow({
    required this.mark,
    required this.diameterMm,
    required this.shape,
    required this.cutMm,
    required this.count,
    this.role,
  });

  final String mark;
  final double diameterMm;

  /// The bend the bar has - `crank`, `straight` - as the detailing engine
  /// names it. The plate draws it; the CSV names it.
  final String shape;

  /// What the bar does: توزيع · معلّق · نوزنج · رئيسي. A role is not a shape, and
  /// the two are separate columns so neither has to stand in for the other.
  ///
  /// Null when nobody knows it. The CSV prints «غير مذكور» - an empty cell reads
  /// as a bar with no role, which is a claim; an unknown one is not.
  final String? role;
  final double cutMm;
  final int count;
}

/// The BBS as CSV, UTF-8, one line per bar mark.
///
/// CSV and not a spreadsheet: an `excel` package changes the lock file, and the
/// lock is a new build, a new APK and a new version number for a file that a
/// spreadsheet already opens. UTF-8 opens in Excel with the Arabic intact.
///
/// Every mark carries its own stock length, its own bar count and its own waste:
/// a waste printed once under the table hides which mark it came from, and the
/// mark is what the site cuts.
String bbsCsv(List<BbsRow> rows, {List<double> stockMm = kStockLengthsMm}) {
  final out = StringBuffer();
  out.writeln('MARK,DIAMETER_MM,ROLE,SHAPE,CUT_MM,COUNT,STOCK_MM,BARS,'
      'WASTE_MM,WASTE_PCT');
  var totalStock = 0.0;
  var totalUsed = 0.0;
  for (final r in rows) {
    final plan = CutPlan.of([
      CutItem(
        mark: r.mark,
        diameterMm: r.diameterMm,
        lengthMm: r.cutMm,
        count: r.count,
      ),
    ], stockMm: stockMm);
    if (plan.byDiameter.isEmpty) {
      // A mark that cannot be cut from any stock is a line of its own, with the
      // reason in the row: a blank stock length would read as "not needed".
      out.writeln('${_q(r.mark)},${_n(r.diameterMm)},${_q(_role(r.role))},'
          '${_q(r.shape)},${_n(r.cutMm)},${r.count},,,,,');
      continue;
    }
    final p = plan.byDiameter.single;
    totalStock += p.stockTotalMm;
    totalUsed += p.usedMm;
    out.writeln('${_q(r.mark)},${_n(r.diameterMm)},${_q(_role(r.role))},'
        '${_q(r.shape)},${_n(r.cutMm)},${r.count},${_n(p.stockMm)},'
        '${p.bars.length},${_n(p.wasteMm)},'
        '${(p.wasteFraction * 100).toStringAsFixed(1)}');
  }
  // The last line is the plan's own total, from the same numbers above it.
  final waste = totalStock - totalUsed;
  out.writeln('TOTAL,,,,,,,,${_n(waste)},'
      '${totalStock == 0 ? "0.0" : (waste / totalStock * 100).toStringAsFixed(1)}');
  return out.toString();
}

String _n(double v) => v == v.roundToDouble()
    ? v.toStringAsFixed(0)
    : v.toStringAsFixed(1);

/// A field quoted when it holds a comma or a quote; marks are Latin and have
/// neither, but a shape description may.
/// The role as the sheet prints it: the word, or «غير مذكور» when nobody said.
String _role(String? role) =>
    (role == null || role.trim().isEmpty) ? 'غير مذكور' : role;

String _q(String s) => s.contains(',') || s.contains('"')
    ? '"${s.replaceAll('"', '""')}"'
    : s;
