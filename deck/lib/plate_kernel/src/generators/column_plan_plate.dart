/// The column plan: every column on the building's grid, and the schedule of
/// the sections it was designed at.
///
/// The column details plate draws one column at a time; the plan is where a
/// reader finds which column is which. The grid, the columns and the beams that
/// frame into them come from the model's own geometry ([GeneralPlanInput]); the
/// table beside it is the design's own rows, one per column per storey group,
/// so a mark on the plan and a row in the table are the same column.
library;

import '../plate_view.dart';
import 'general_plan.dart';
import 'schedule_table.dart';

/// The headings a column schedule prints.
const List<ScheduleColumn> columnPlanHeadings = <ScheduleColumn>[
  ScheduleColumn('MARK', 18),
  ScheduleColumn('SIZE mm', 24),
  ScheduleColumn('MAIN BARS', 40),
  ScheduleColumn('TIES', 34),
  ScheduleColumn('COVER', 20),
];

/// A column plan and its schedule.
class ColumnPlanPlate {
  const ColumnPlanPlate({
    required this.plan,
    required this.rows,
    this.tableTitle = 'COLUMN SCHEDULE',
    this.scaleDenominator = 100,
    this.printedTextMm = 2.5,
  });

  final GeneralPlanInput plan;
  final List<List<String>> rows;
  final String tableTitle;
  final double scaleDenominator;
  final double printedTextMm;

  List<PlateView> viewsAt(double d) => <PlateView>[
        GeneralPlan(input: plan, scaleDenominator: d).view(),
        ScheduleTable(
          title: tableTitle,
          columns: columnPlanHeadings,
          rows: rows,
          scaleDenominator: d,
          printedTextMm: printedTextMm,
        ).view(),
      ];
}
