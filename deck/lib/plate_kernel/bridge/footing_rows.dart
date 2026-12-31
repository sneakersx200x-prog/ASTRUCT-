/// The building's footings as plate inputs, from the project's own design.
///
/// The config is the project's ([footingsConfigOf]) and the design is the
/// engine's ([footingsForModel]) on the building's own model: the same pad the
/// footings page shows is the pad this plate draws. A project that has not
/// entered a number the design needs gets no rows and the reason named - never a
/// pad sized on a stand-in.
library;

import '../../engine/design/column/column_engine.dart';
import '../../engine/design/column/columns_config_of.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/results/footing_seismic.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/design/model/footings_for_3d.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../plate_kernel.dart';

/// The building's footings, designed once.
///
/// The plate and the general bar schedule both read this: a footing drawn on
/// its own sheet and the bars counted in the schedule have to be the same pad,
/// and two calls to the engine would be two pads with one name.
FootingsDesign footingsDesignForModel(
  BuildingModel model,
  Project project, {
  FootingsConfig? config,
  ColumnsConfig? columnsConfig,
}) {
  final FootingsConfig c = config ?? footingsConfigOf(project);
  final ({double? fcu, double? fy}) grades =
      gradesOf(model: model, project: project);
  final ColumnsConfig columns = columnsConfig ??
      footingsColumnsConfigOf(
        model: model,
        project: project,
        fcu: grades.fcu ?? c.fcu,
        fy: grades.fy ?? c.fy,
      );
  return footingsForModel(
    model,
    config: c,
    columnsConfig: columns,
    // The project's own seismic run, the same one the footings screen passes:
    // a pad sized on gravity beside a pad sized on 0.90 D -/+ E is two pads
    // for one column.
    seismic: footingSeismicOf(project),
    lateralCases: lateralCasesOf(project, model: model).cases,
  );
}

/// Every footing the design reached, as a plate input.
///
/// The mesh is the design's own: the bars each way, their diameters and their
/// spacings, with the column the pad carries so the plan draws the stub it
/// actually stands under.
List<FootingPlateInput> footingInputsForModel(
  BuildingModel model,
  Project project, {
  List<String>? refusals,
}) {
  final FootingsConfig config = footingsConfigOf(project);
  // The columns' own config, built the way the columns screen builds it: the
  // plate used to hand the engine the column's ends alone, so the pad on the
  // sheet stood on a column the screen never designed, and the two answers to
  // one question were two different pads. A config carries the ends and the
  // grades, so it goes in place of them, not beside them.
  final ({double? fcu, double? fy}) grades =
      gradesOf(model: model, project: project);
  final ColumnsConfig columnsConfig = footingsColumnsConfigOf(
    model: model,
    project: project,
    fcu: grades.fcu ?? config.fcu,
    fy: grades.fy ?? config.fy,
  );
  final FootingsDesign design = footingsDesignForModel(
    model,
    project,
    config: config,
    columnsConfig: columnsConfig,
  );
  if (design.refusal != null) {
    refusals?.add(design.refusal!);
    return const <FootingPlateInput>[];
  }
  for (final FootingSkipped s in design.skipped) {
    // These refusals are printed on a page, not drawn: each reason is a
    // dictionary key and the page translates it. Filling the key here printed
    // «C1: the column has no design rows…» nine times on an Arabic screen.
    refusals?.add('${s.column}: '
        '${s.reasons.map((FootingReason r) => trf(r.key, r.args)).join(' · ')}');
  }
  final List<FootingPlateInput> rows = <FootingPlateInput>[
    for (final FootingResult f in design.results)
      if (f.sizeBM > 0 && f.sizeLM > 0 && f.thicknessMm > 0)
        FootingPlateInput(
          mark: f.code,
          // The design states the pad in metres; the plate draws millimetres.
          lengthMm: f.sizeLM * 1000,
          widthMm: f.sizeBM * 1000,
          thicknessMm: f.thicknessMm,
          // The column the pad stands under, from the same design row that
          // sized the pad around it. It used to be dropped here, and the plan
          // then printed that the model held no column - a sentence the sheet
          // has no way to know and which was untrue: the engine had sized this
          // pad against that column's own B and H. The pad's length axis is the
          // column's H and its width axis the column's B, the same letters the
          // engine sizes the two sides with.
          columnLengthMm: f.columnHMm,
          columnWidthMm: f.columnBMm,
          columnMark: f.code.split('-').first,
          coverMm: config.coverOverrideMm ?? 50,
          bars: <FootingBarLine>[
            FootingBarLine(
              mark: 'B',
              diameterMm: config.footingBarMm,
              spacingMm: f.spacingB,
              direction: 'y',
            ),
            FootingBarLine(
              mark: 'L',
              diameterMm: config.footingBarMm,
              spacingMm: f.spacingL,
              direction: 'x',
            ),
          ],
        ),
  ];
  // A row the filter dropped is a row that leaves without a word: the design
  // sized it and the plate cannot draw a pad of no size, and the reader was
  // told neither. Each one is named with the three numbers that failed.
  for (final FootingResult f in design.results) {
    if (f.sizeBM > 0 && f.sizeLM > 0 && f.thicknessMm > 0) continue;
    refusals?.add('${f.code}: the design gave no size to draw - '
        'B ${f.sizeBM} m, L ${f.sizeLM} m, t ${f.thicknessMm} mm');
  }
  // And a set that comes back empty says why, even when no refusal was
  // reached: the design's own sentence, which names the column, the exit and
  // the number that sent it there. An empty list with nothing beside it is the
  // shape that cost a session on the CAD path: a plate that is not there and
  // no one able to say why.
  //
  // Said plainly: no test in this tree reaches this branch. Every project that
  // came back empty so far had already named its reason above - the design's
  // refusal or a skipped column - so the line is a guard on the invariant
  // rather than a path with a red-before behind it. It stays because the
  // invariant is the point: an empty list with an empty refusal list beside it
  // must be impossible, and this is where that is enforced.
  if (rows.isEmpty && (refusals == null || refusals.isEmpty)) {
    refusals?.add(design.whyEmpty ??
        'the footing design produced no row and named no reason');
  }
  return rows;
}
