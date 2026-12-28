// The chain: a project and its model in, the designs and the bill out.
//
// This is reading and computing, not drawing: it was inside the results screen,
// where the report's own quantity sheet had no way to reach it, and a sheet that
// recomputes a bill is a second answer to one question. The screen and the sheet
// both call this now, so the numbers on the page and the numbers on the paper
// come from one run.
//
// Keys, not sentences: what this returns about a refusal is a flag and the list
// of what is missing, and the reader says it in its own language. A sentence
// built here would be built in whatever language the caller happened to have set
// when it ran, and the English sheet would print Arabic.

import '../design/column/column_engine.dart';
import '../design/column/columns_config_of.dart';
import '../design/column/effective_length.dart';
import '../design/foundation/footing_engine.dart';
import '../design/misc/frame3_for_model.dart';
import '../design/model/building_model.dart';
import '../design/model/footings_for_3d.dart' show kFootingsModule;
import '../design/quantities/concrete_rows.dart';
import '../design/quantities/project_materials.dart';
import '../design/quantities/quantity_board.dart';
import '../design/schedule/schedule_engine.dart';
import '../design/slab/slab_panels_for_model.dart';
import '../design/slab/slab_two_way.dart';
import '../input/materials/material_inputs.dart';
import '../input/project/project.dart';
import '../input/project/project_inputs.dart';
import 'footing_seismic.dart';
import 'lateral_cases.dart';

/// One reading of one project: the designs, the bill and the materials, all
/// from the same run.
class ProjectReading {
  const ProjectReading({
    required this.grades,
    required this.columns,
    required this.footings,
    required this.schedule,
    required this.board,
    required this.materials,
    required this.rows,
    required this.lateralCases,
    required this.footingSeismic,
    required this.billEmpty,
  });

  /// The grades the project states, and the ones it does not. Empty [unset]
  /// means the chain ran; a name in it means nothing below was designed.
  final MaterialsReadiness grades;

  final ColumnsDesign? columns;
  final FootingsDesign? footings;
  final BarSchedule? schedule;
  final QuantityBoard? board;
  final ProjectMaterials? materials;
  final List<ConcreteRow> rows;

  /// The project's own lateral cases and its seismic axial, read once here so a
  /// reader does not pay for the seismic run a second time.
  final LateralCases lateralCases;
  final FootingSeismic? footingSeismic;

  /// True when the bill came back with no member at all: the reader says so in
  /// its own words instead of drawing an empty table.
  final bool billEmpty;

  /// Read the project. Expensive: the column design solves every beam line and
  /// the footings design runs the whole chain, so this is called once per change
  /// of the project's values and not once per rebuild.
  static ProjectReading read({
    required Project project,
    required BuildingModel model,
  }) {
    final ProjectInputs inputs = ProjectInputs(
      project: project,
      beamWidthMm: model.beamWidthM * 1000,
      columnLeastDimensionMm: model.columnSideM * 1000,
    );
    final MaterialsReadiness grades = materialsReadiness(inputs);
    QuantityBoard? board;
    ProjectMaterials? materials;
    ColumnsDesign? columns;
    FootingsDesign? footings;
    BarSchedule? schedule;
    List<ConcreteRow> rows = const <ConcreteRow>[];
    bool billEmpty = false;
    final LateralCases lateralCases = lateralCasesOf(project);
    final FootingSeismic? footingSeismic = footingSeismicOf(project);
    if (grades.complete) {
      final ColumnsConfig columnsConfig = columnsConfigOf(
        model: model,
        project: project,
        fcu: grades.fcu,
        fy: grades.fy,
      );
      columns = modelColumnDesign(model, lateralCases.cases, columnsConfig);
      footings = footingsForModel(
        model,
        config: footingsConfigOf(project, grades) ??
            FootingsConfig(fcu: grades.fcu, fy: grades.fy),
        seismic: footingSeismic,
        columnsConfig: columnsConfig,
        lateralCases: lateralCases.cases,
      );
      final SlabPanels slabPanels = slabPanelsForModel(model);
      schedule = scheduleForModel(
        model,
        panels: <({String id, TwoWayDesign design})>[
          for (final SlabPanel p in slabPanels.panels) p.forSchedule,
        ],
      );
      board = QuantityBoard.of(
        model: model,
        columns: columns,
        footings: footings,
        schedule: schedule,
      );
      rows = <ConcreteRow>[
        ...slabRows(model),
        ...beamRows(model, model.beamDepthPerLine),
        ...columnRows(columns),
        ...footingRows(footings),
        // A footing set that came back empty says why, on the bill, in the
        // same shape as the parts below: an empty list of pads reads as a
        // building with no footings.
        if (footings != null && footings.results.isEmpty)
          ConcreteRow(
            id: 'footings',
            partId: 'footings',
            member: 'Footings',
            section: '',
            missing: footings.refusal ?? 'no footing has been designed',
          ),
        ...pileCapRows(null),
        // The two parts this path does not count are rows that say so, not rows
        // that are absent: a page that does not name a part reads as a building
        // without one.
        ConcreteRow(
          id: 'stair',
          partId: 'stair',
          member: 'Stair',
          section: '',
          missing: 'no stair cell is marked, so no stair is counted',
        ),
        ConcreteRow(
          id: 'tie_beams',
          partId: 'tie_beams',
          member: 'Tie beams',
          section: '',
          missing: 'no tie-beam design has run for this project',
        ),
      ];
      billEmpty = rows.isEmpty;
      materials = projectMaterials(
        model: model,
        board: board,
        inputs: MaterialInputs.read(project),
      );
    }
    return ProjectReading(
      grades: grades,
      columns: columns,
      footings: footings,
      schedule: schedule,
      board: board,
      materials: materials,
      rows: rows,
      lateralCases: lateralCases,
      footingSeismic: footingSeismic,
      billEmpty: billEmpty,
    );
  }
}

/// The column end case the project holds, or null when it holds none: a column
/// whose ends nobody stated is refused, not designed on a guessed slenderness.
ColumnEndCase? columnEndCaseOfProject(Project project) => columnEndCaseOf(project);

/// The footings config the project states, or null when it is short a number.
FootingsConfig? footingsConfigOf(Project project, MaterialsReadiness grades) {
  final double? qAllow = project.maybeNumber(kFootingsModule, 'qAllow');
  final double? foundingDepth = project.maybeNumber(kFootingsModule, 'foundingDepth');
  final double? cover = project.maybeNumber(kFootingsModule, 'cover');
  final double? fcu = project.maybeNumber(kFootingsModule, 'fcu') ?? grades.fcu;
  final double? fy = project.maybeNumber(kFootingsModule, 'fy') ?? grades.fy;
  final double? serviceRatio = project.maybeNumber(kFootingsModule, 'serviceRatio');
  final double? soilDensity = project.maybeNumber(kFootingsModule, 'soilDensity');
  final double? concreteDensity = project.maybeNumber(kFootingsModule, 'concreteDensity');
  if (qAllow == null ||
      foundingDepth == null ||
      cover == null ||
      fcu == null ||
      fy == null ||
      serviceRatio == null) {
    return null;
  }
  return FootingsConfig(
    qAllow: qAllow,
    foundingDepth: foundingDepth,
    coverOverrideMm: cover,
    correctedCover: true,
    fcu: fcu,
    fy: fy,
    serviceRatio: serviceRatio,
    soilDensity: soilDensity,
    concreteDensity: concreteDensity,
  );
}
