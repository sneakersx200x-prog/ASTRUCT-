// The building's column config, in one place.
//
// A column is one column. The columns screen designs it, the footings stand on
// it, the 3D draws what the footings stand on - and each of those paths used to
// assemble its own `ColumnsConfig`, or let the footing engine assemble a
// partial one from the grades and the ends alone. The numbers that were not in
// that partial config are not decoration: the clear height is the height less
// the beam, and the effective length comes from it, so a footing set designed
// on the defaults sized its columns on storeys nobody measured.
//
// Measured on four buildings against five configs (180 columns): 27 of them
// came out at a different section inside the footing engine than on the
// column's own screen, up to 100 mm apart - 450 x 450 on the screen and
// 400 x 400 under the footing on the same column.
//
// So the config is built here, once, from the model and the project, and every
// path that designs a column takes this one.

import '../../input/covers/cover_table.dart'
    show CoverColumn, designCover;
import '../../input/project/crack_section.dart';
import '../../input/project/project.dart';
import '../../input/project/project_inputs.dart';
import '../misc/frame3_for_model.dart' show LateralCase;
import '../model/building_model.dart';
import 'column_engine.dart';
import 'effective_length.dart';

/// The bracing state the project states for its columns, cl 6-4-2 on p.6-41.
///
/// The project answers it per direction, because a building is braced by the
/// walls that carry the horizontal force in that direction and may have them in
/// one direction and not the other. Two keys, `model.columnBraceX` and
/// `model.columnBraceY`, each 1 for braced and 2 for unbraced; absent is
/// "nobody said", and nobody said is not unbraced.
///
/// One column is designed biaxially on one H0, so the two answers are reduced
/// to the one that governs: braced only when BOTH directions are braced, and
/// unknown when either direction is unknown. A building braced in X and not in
/// Y is an unbraced column, which is the tighter table and the longer H0 -
/// designing it on the braced ratio of the direction it is braced in would
/// shorten the column in the direction that has nothing holding it.
BraceState columnBraceOf(Project? p) {
  final int? x = p?.maybeNumber('model', 'columnBraceX')?.round();
  final int? y = p?.maybeNumber('model', 'columnBraceY')?.round();
  if (x == null || y == null) return BraceState.unknown;
  if (x == 2 || y == 2) return BraceState.unbraced;
  if (x == 1 && y == 1) return BraceState.braced;
  return BraceState.unknown;
}

/// The building's own column config: one set of grades, one cover, one floor
/// count, one pair of heights, one pair of ends.
///
/// [fcu] and [fy] are the caller's, and null is a value: the check mode of the
/// columns screen passes the grades it was given and nothing else, and a config
/// with no grade refuses rather than designing on a default.
ColumnsConfig columnsConfigOf({
  BuildingModel? model,
  Project? project,
  required double? fcu,
  required double? fy,
  // The lateral cases the design is to take, and whether the project is
  // seismic at all. Passed in rather than read from the results layer: the
  // config asks the caller that already holds the cases, and the caller that
  // holds none is the one this gate exists for.
  //
  // Without these two the gate on [ColumnsConfig.seismicCaseRefusal] could not
  // fire from the app at all: this function built every config with no
  // `seismic` on it, so a 64 m building - whose seismic run stops at 8-b-2
  // p.156, the 60 m limit of the period formula - was designed on gravity and
  // the table came out complete.
  bool? seismicProject,
  List<LateralCase>? lateralCases,
}) {
  final ProjectInputs inputs = ProjectInputs(
    project: project,
    beamWidthMm: (model?.beamWidthM ?? 0.25) * 1000,
    columnLeastDimensionMm: (model?.columnSideM ?? 0.3) * 1000,
  );
  final List<double>? heights = model?.storeyHeights;
  final ColumnEndCase? endCase = columnEndCaseOf(project);
  return ColumnsConfig(
    fcu: fcu,
    fy: fy,
    seismic: seismicProject,
    seismicCaseComputed:
        lateralCases == null ? null : lateralCases.any((LateralCase c) => c.isSeismic),
    keManual: columnKeManual(inputs),
    // The cover the column is designed with: the cover card's number raised to
    // جدول (٤-١٣) ص.٤-٧٢ for the project's exposure section and to the
    // column's own bar. 25 mm alone is a cover the table allows for section 1
    // at f_cu > 25 and for nothing else, so a section-3 building was designed
    // and drawn 5 mm shallow.
    coverMm: designCover(
      typedMm: coverInputs(inputs).columnMm,
      section: projectExposureSection(project),
      column: CoverColumn.general,
      fcu: fcu ?? 0,
      largestBarMm: const ColumnsConfig().barDiaMm,
    ).mm,
    nFloors: model?.floors ?? 5,
    hGroundM: heights != null && heights.isNotEmpty ? heights.first : 3.5,
    hTypicalM: heights != null && heights.length > 1 ? heights[1] : 3.0,
    // The depths are the model's own, already in mm - the field is named in mm
    // and the column engine divides by 1000 itself. Multiplying here fed the
    // engine 700 000 mm, the clear height came out negative, and every column
    // was designed as short because a negative slenderness ratio is under every
    // cap. Passed as it is.
    beamMaxDepthMm: model == null || model.beamDepthPerLine.isEmpty
        ? 0
        : model.beamDepthPerLine.values.reduce(
            (double a, double b) => a > b ? a : b,
          ),
    // The ends are the project's, and only the project's: a column whose ends
    // nobody stated is refused, not designed on a guessed slenderness.
    topEndCase: endCase,
    bottomEndCase: endCase,
    // The bracing is the project's own answer, per direction and reduced to
    // the one that governs. It used to be passed by nobody at all: every
    // config took `BraceState.unknown`, every column was read from the
    // unbraced table, and with ends (1,1) that is 1.20 - the loosest cell of
    // the looser table, on a building nobody had said was unbraced.
    brace: columnBraceOf(project),
  );
}

/// The grades the project's materials give, for the paths that have no grade of
/// their own to pass.
({double? fcu, double? fy}) gradesOf({BuildingModel? model, Project? project}) {
  final ProjectInputs inputs = ProjectInputs(
    project: project,
    beamWidthMm: (model?.beamWidthM ?? 0.25) * 1000,
    columnLeastDimensionMm: (model?.columnSideM ?? 0.3) * 1000,
  );
  final MaterialsReadiness g = materialsReadiness(inputs);
  return (fcu: g.fcu, fy: g.fy);
}
