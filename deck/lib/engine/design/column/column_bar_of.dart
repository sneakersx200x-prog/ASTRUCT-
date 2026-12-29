// The column's longitudinal bar, for everything that is not the column design.
//
// The bar is a result, not an input: the design picks it per column and
// `ColumnsDesign.largestBarDiaMm` carries the one it settled on, 0 when no
// group is active. Two other readers need it - the wall's `dc` in
// `wallsInputsOf`, and the pad's dowels - and both used to read the config's
// default 16 mm, a number no design chose. This function is the one source
// they share.
//
// It runs the design the same way the reading does - `designWithCoverForItsBar`
// runs it, reads the cover for the bar it settled on, and runs it again - and
// keeps the answer against the project's write count: a number typed anywhere
// in the project bumps that count, so a cached bar cannot outlive the inputs it
// was designed on.
import '../../input/project/project.dart';
import '../../results/lateral_cases.dart';
import '../../results/seismic_base_shear.dart';
import '../model/building_model.dart';
import 'column_engine.dart';
import 'columns_config_of.dart';

/// The bar the column design settled on, in mm, or 0 when there is no design.
///
/// Zero is not a bar: the readers test `> 0` and refuse by name when it is 0 -
/// a project with no grid, no grades or no ends has no column design, and a
/// pad's dowel or a wall's `dc` sized on a bar nobody chose is the defect this
/// replaces.
final Map<Project, ({int writes, double bar})> _columnBarCache =
    <Project, ({int writes, double bar})>{};

double columnBarFor(Project? project, BuildingModel? model) {
  if (project == null || model == null) return 0;
  final int writes = project.writeCount;
  final ({int writes, double bar})? cached = _columnBarCache[project];
  if (cached != null && cached.writes == writes) return cached.bar;
  final LateralCases cases = lateralCasesOf(project, model: model);
  final ({double? fcu, double? fy}) grades = gradesOf(
    model: model,
    project: project,
  );
  final bool seismic = seismicReportOf(project) != null;
  final ColumnsDesign design = designWithCoverForItsBar(
    designAt: (ColumnsConfig c) => modelColumnDesign(model, cases.cases, c),
    configFor: (double largestBarMm) => columnsConfigOf(
      model: model,
      project: project,
      fcu: grades.fcu,
      fy: grades.fy,
      seismicProject: seismic,
      lateralCases: cases.cases,
      largestBarMm: largestBarMm == 0
          ? ColumnsConfig.defaultBarDiaMm
          : largestBarMm,
    ),
  );
  final double bar = design.largestBarDiaMm;
  _columnBarCache[project] = (writes: writes, bar: bar);
  return bar;
}
