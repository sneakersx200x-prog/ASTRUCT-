import '../../claude/bar_schedule_table.dart';
import '../entity.dart';
import 'bbs_csv.dart';
import 'bbs_shape_index.dart';
import 'cut_plan.dart';

/// The kernel's own bar rows, read into the cut plan and the CSV.
///
/// The mark stays the kernel's mark: this file does not number anything. It
/// reads [BarRow] and writes nothing back into the schedule table, so the plate
/// and the BBS cannot disagree about which bar is which.
List<BbsRow> bbsRowsFromKernel(List<BarRow> rows) => [
      for (final r in rows)
        BbsRow(
          mark: '${r.mark}',
          diameterMm: r.diameterMm,
          shape: r.shape,
          cutMm: r.cutLengthMm,
          count: r.count,
          role: r.role,
        ),
    ];

/// The cut plan for the whole schedule: every kernel row, by diameter.
CutPlan cutPlanFromKernel(List<BarRow> rows,
        {List<double> stockMm = kStockLengthsMm}) =>
    CutPlan.of([
      for (final r in rows)
        CutItem(
          mark: '${r.mark}',
          diameterMm: r.diameterMm,
          lengthMm: r.cutLengthMm,
          count: r.count,
        ),
    ], stockMm: stockMm);

/// The BBS CSV for the whole schedule.
String bbsCsvFromKernel(List<BarRow> rows,
        {List<double> stockMm = kStockLengthsMm}) =>
    bbsCsv(bbsRowsFromKernel(rows), stockMm: stockMm);

/// The drawing cell's prims for one kernel row - what `drawingOf:` returns.
///
/// The row carries the mark; the index carries the geometry. A mark the
/// detailing data does not cover draws nothing, and [BarShapeIndex.problemFor]
/// says why in the words that name the gap.
List<Ent> sketchPrimsForRow(
  BarRow row,
  BarShapeIndex index, {
  required double widthMm,
  required double heightMm,
}) =>
    sketchPrimsFor(row.mark, index, widthMm: widthMm, heightMm: heightMm);
