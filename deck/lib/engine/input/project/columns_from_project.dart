// The building's columns, read off the project.
//
// Three pages ask the same question of the same project: the columns page shows
// the design, the footings page sizes the pads under it, and the tie beams page
// runs the ties between those pads. Each of them used to receive the design as a
// constructor argument that only a test ever passed, so the routed page opened
// with nothing and said "the design did not run" on a project that held every
// number the design needs. The reader lives here once, and the three pages call
// it instead of each building its own copy.
import '../../design/column/column_engine.dart';
import '../../design/column/effective_length.dart';
import '../../design/foundation/footing_engine.dart';
import '../../design/model/building_model.dart';
import '../../design/model/footings_for_3d.dart' show kFootingsModule;
import '../covers/cover_inputs.dart';
import 'project.dart';
import 'project_inputs.dart';

/// The two numbers the cover rule and the effective length need, from the
/// project and its model. One place, so a page cannot read the beam's width
/// from one field and the column's least dimension from another.
ProjectInputs columnsInputsFrom(Project? project, BuildingModel? model) =>
    ProjectInputs(
      project: project,
      beamWidthMm: (model?.beamWidthM ?? 0.25) * 1000,
      columnLeastDimensionMm: (model?.columnSideM ?? 0.3) * 1000,
    );

/// The config the column engine is asked to design on, for this project.
///
/// The grades are the caller's when it has them - the columns page lets the
/// engineer state them on the page - and the project's otherwise. The cover,
/// the floor count and the two heights are the building's, always: a column
/// designed on a cover from another building is a column for another building.
ColumnsConfig columnsConfigFromProject(
  Project? project, {
  BuildingModel? model,
  double? fcu,
  double? fy,
  bool ends = false,
}) {
  final ProjectInputs inputs = columnsInputsFrom(project, model);
  final double? ke = columnKeManual(inputs);
  final List<double>? heights = model?.storeyHeights;
  return ColumnsConfig(
    fcu: fcu,
    fy: fy,
    keManual: ke,
    coverMm: durabilityCoverFrom(inputs),
    nFloors: model?.floors ?? 5,
    hGroundM: heights != null && heights.isNotEmpty ? heights.first : 3.5,
    hTypicalM: heights != null && heights.length > 1 ? heights[1] : 3.0,
    beamMaxDepthMm: model == null || model.beamDepthPerLine.isEmpty
        ? 0
        : model.beamDepthPerLine.values
                .reduce((double a, double b) => a > b ? a : b) *
            1000,
    // The ends are the workbook's own case (table 6-1, case 1 at each end) only
    // for the check: the engine's design leaves them to the project, and a
    // column whose ends nobody stated is refused rather than designed on the
    // loosest cell of the wrong table.
    topEndCase: ends ? ColumnEndCase.one : null,
    bottomEndCase: ends ? ColumnEndCase.one : null,
  );
}

/// The columns of the open project, or null when the project has no building to
/// design them on.
///
/// Null is the honest answer for a project with no grid: a column page that
/// designed on the app's own building is the defect this reader exists to stop.
ColumnsDesign? columnsDesignFromProject(
  Project? project, {
  BuildingModel? model,
  ColumnsConfig? config,
}) {
  final BuildingModel? m = model;
  if (m == null) return null;
  final ProjectInputs inputs = columnsInputsFrom(project, m);
  final MaterialsReadiness grades = materialsReadiness(inputs);
  final ColumnsConfig cfg =
      config ??
      columnsConfigFromProject(
        project,
        model: m,
        fcu: grades.fcu,
        fy: grades.fy,
      );
  return modelColumnDesign(m, cfg);
}

/// The soil and the materials the pads are sized on, read off the project.
///
/// The same six keys the footings page writes, so the tie beam page measures
/// its ties between the pads that page sized and not between pads of its own.
FootingsConfig footingsConfigFromProject(Project? p) => FootingsConfig(
  qAllow: p?.maybeNumber(kFootingsModule, 'qAllow'),
  foundingDepth: p?.maybeNumber(kFootingsModule, 'foundingDepth'),
  coverOverrideMm: p?.maybeNumber(kFootingsModule, 'cover'),
  columnCoverMm: durabilityCoverFrom(ProjectInputs(project: p)),
  correctedCover: true,
  fcu: p?.maybeNumber(kFootingsModule, 'fcu'),
  fy: p?.maybeNumber(kFootingsModule, 'fy'),
  serviceRatio: p?.maybeNumber(kFootingsModule, 'serviceRatio'),
);

/// The pads under the open project's columns, or null when the project has no
/// building or the soil values are not entered.
FootingsDesign? footingsDesignFromProject(Project? project, {BuildingModel? model}) {
  final BuildingModel? m = model;
  if (m == null || project == null) return null;
  return footingsForModel(m, config: footingsConfigFromProject(project));
}
