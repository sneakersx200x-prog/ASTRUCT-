import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/column_plan_dxf.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/schedule/bar_schedules.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/engine/results/lateral_cases.dart';

// How many elements of the reference building the drawing can actually show a
// section for. The card is a promise per element: a column with no designed
// group, or a span the schedule could not lay bars out for, is an element whose
// section the drawing says it has not got. Counting them here is what keeps the
// number honest - a number reported by hand is a number nobody re-checks.
void main() {
  Project project() => Project(
    name: 'مبنى',
    modules: <String, Map<String, dynamic>>{
      'model': <String, dynamic>{
        'xSpans': <double>[5, 5, 5],
        'ySpans': <double>[4, 4],
        'floors': 3,
        'storeyHeights': <double>[3.1, 3.1, 3.1],
        'columnSideM': 0.4,
        'beamWidthM': 0.25,
        'slabThicknessM': 0.16,
        'columnBraceX': 1,
        'columnBraceY': 1,
        'braceConditions': true,
        'columnEndCase': 1,
      },
      'loads': <String, dynamic>{
        'gConc': 24.0,
        'finishes': 1.5,
        'plaster': 0.5,
        'partitions': 1.0,
        'extra': 0.5,
        'roofFinishes': 1.5,
        'live': 2.0,
        'roofLive': 1.0,
      },
      'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
      'cover': <String, dynamic>{
        'aggregateSize': 20,
        // The exposure section, stated: the column's cover is read from
        // Table 4-13 through it, and the four member covers are then the
        // table's own.
        'crackSection': 'first',
      },
    },
  );

  test('every element of the reference building has a section the card draws',
      () {
    final Project p = project();
    ensureProjectCover(p);
    final BuildingModel m = BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[4, 4],
      floors: 3,
      storeyHeights: const <double>[3.1, 3.1, 3.1],
      columnSideM: 0.4,
      beamWidthM: 0.25,
      slabThicknessM: 0.16,
    );
    final ProjectInputs inputs = ProjectInputs(
      project: p,
      beamWidthMm: m.beamWidthM * 1000,
      columnLeastDimensionMm: m.columnSideM * 1000,
    );
    final MaterialsReadiness grades = materialsReadiness(inputs);

    final ColumnsConfig config = columnsConfigOf(
      model: m,
      project: p,
      fcu: grades.fcu,
      fy: grades.fy,
    );
    final ColumnsDesign design = modelColumnDesign(
      m,
      lateralCasesOf(p, model: m).cases,
      config,
    );
    final ColumnPlanDxf plan = ColumnPlanDxf(model: m, groups: design.groups);
    final int columns = m.columns
        .where((ColumnNode c) => plan.groupFor(c) != null)
        .length;

    final double aggregateMm = p.maybeNumber('cover', 'aggregateSize') ?? 0;
    int beams = 0;
    int spans = 0;
    for (final BeamLine line in m.beamLines) {
      final BeamLineDesign? lineDesign =
          designBeamLineWithLoads(m, line, fcu: grades.fcu!, fy: grades.fy!);
      if (lineDesign == null) {
        spans += line.beams.length;
        continue;
      }
      final List<ElementSchedule> elements = beamElementSchedules(
        m,
        line,
        lineDesign,
        project: p,
        coverMm: lineDesign.inputs.coverMm,
        nominalMaxAggMm: aggregateMm,
      );
      for (final ElementSchedule e in elements) {
        spans++;
        final bool hasBottom =
            e.rows.any((BarScheduleRow r) => r.role == 'bottom' && r.count > 0);
        if (hasBottom && lineDesign.design.depthMm > 0) beams++;
      }
    }

    // ignore: avoid_print
    print('SECTIONS columns=$columns beams=$beams spans=$spans '
        'of=${m.columns.length + spans}');

    expect(columns, m.columns.length,
        reason: 'a column of the reference building has no section to draw');
    expect(beams, spans,
        reason: 'a span of the reference building has no section to draw');
  });
}
