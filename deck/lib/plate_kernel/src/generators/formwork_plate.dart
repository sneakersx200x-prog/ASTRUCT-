/// The formwork plate: the plan the carpenter sets out from, and the table of
/// what he has to cut.
library;

import '../plate_view.dart';
import 'general_plan.dart';
import 'schedule_table.dart';

/// The headings a formwork table prints.
const List<ScheduleColumn> formworkHeadings = <ScheduleColumn>[
  ScheduleColumn('MARK', 14),
  ScheduleColumn('TYPE', 18),
  ScheduleColumn('SIZE mm', 24),
  ScheduleColumn('SOFFIT', 20),
  ScheduleColumn('SIDE m2', 18),
];

/// A formwork plate: the plan and its table.
class FormworkPlate {
  const FormworkPlate({
    required this.plan,
    required this.rows,
    this.title = 'FORMWORK PLAN',
    this.tableTitle = 'FORMWORK SCHEDULE',
    this.scaleDenominator = 100,
    this.printedTextMm = 2.5,
  });

  final GeneralPlanInput plan;
  final List<List<String>> rows;
  final String title;
  final String tableTitle;
  final double scaleDenominator;
  final double printedTextMm;

  List<PlateView> viewsAt(double d) => <PlateView>[
        GeneralPlan(input: plan, scaleDenominator: d).view(),
        ScheduleTable(
          title: tableTitle,
          columns: formworkHeadings,
          rows: rows,
          scaleDenominator: d,
          printedTextMm: printedTextMm,
        ).view(),
      ];
}
