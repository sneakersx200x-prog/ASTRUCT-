/// The slab plan: every panel of the building on one plan, and the schedule of
/// what each one is.
///
/// The slab plate draws one panel, which is what a single-panel fixture needs
/// and not what a building's slab plan is: a plan of six panels read on site is
/// one drawing with six marks on it and a table that says what each mark is -
/// thickness, bottom steel, top steel. The plan itself comes from the model's
/// own grid and panels ([GeneralPlanInput]); this adds the table beside it.
library;

import '../plate_view.dart';
import 'general_plan.dart';
import 'schedule_table.dart';

/// The headings a slab schedule prints.
const List<ScheduleColumn> slabScheduleHeadings = <ScheduleColumn>[
  ScheduleColumn('MARK', 14),
  ScheduleColumn('SIZE mm', 26),
  ScheduleColumn('THICK', 16),
  ScheduleColumn('BOTTOM', 40),
  ScheduleColumn('TOP', 40),
];

/// A slab plan and its schedule.
class SlabPlanPlate {
  const SlabPlanPlate({
    required this.plan,
    required this.rows,
    this.tableTitle = 'SLAB SCHEDULE',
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
          columns: slabScheduleHeadings,
          rows: rows,
          scaleDenominator: d,
          printedTextMm: printedTextMm,
        ).view(),
      ];
}
