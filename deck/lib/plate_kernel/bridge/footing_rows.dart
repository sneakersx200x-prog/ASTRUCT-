/// The building's footings as plate inputs, from the project's own design.
///
/// The config is the project's ([footingsConfigOf]) and the design is the
/// engine's ([footingsForModel]) on the building's own model: the same pad the
/// footings page shows is the pad this plate draws. A project that has not
/// entered a number the design needs gets no rows and the reason named - never a
/// pad sized on a stand-in.
library;

import '../../engine/design/column/effective_length.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/design/model/footings_for_3d.dart';
import '../../engine/input/project/project.dart';
import '../plate_kernel.dart';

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
  // The column's ends, from the same key the columns screen and the footings
  // screen read: a footing takes the column's own base numbers, and a column
  // with no stated ends has none to take.
  final ColumnEndCase? endCase = columnEndCaseOf(project);
  final FootingsDesign design = footingsForModel(
    model,
    config: config,
    topEndCase: endCase,
    bottomEndCase: endCase,
    lateralCases: lateralCasesOf(project).cases,
  );
  if (design.refusal != null) {
    refusals?.add(design.refusal!);
    return const <FootingPlateInput>[];
  }
  for (final FootingSkipped s in design.skipped) {
    refusals?.add('${s.column}: ${s.reason}');
  }
  return <FootingPlateInput>[
    for (final FootingResult f in design.results)
      if (f.sizeBM > 0 && f.sizeLM > 0 && f.thicknessMm > 0)
        FootingPlateInput(
          mark: f.code,
          // The design states the pad in metres; the plate draws millimetres.
          lengthMm: f.sizeLM * 1000,
          widthMm: f.sizeBM * 1000,
          thicknessMm: f.thicknessMm,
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
}
