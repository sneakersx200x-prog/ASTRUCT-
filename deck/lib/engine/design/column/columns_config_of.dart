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
import '../../input/dimensions.dart';
import '../../input/project/crack_section.dart';
import '../../input/project/project.dart';
import '../../input/project/project_inputs.dart';
import '../frame/stiffness_factors.dart';
import '../misc/frame3_for_model.dart' show LateralCase;
import '../../results/lateral_cases.dart';
import '../../results/seismic_base_shear.dart';
import '../model/building_model.dart';
import 'column_engine.dart';
import 'effective_length.dart';

/// The bracing the project states for its columns, direction by direction,
/// cl 6-4-2 on p.6-41.
///
/// The project answers it per direction, because a building is braced by the
/// walls that carry the horizontal force in that direction and may have them in
/// one direction and not the other. Two keys, `model.columnBraceX` and
/// `model.columnBraceY`, each 1 for braced and 2 for unbraced; absent is
/// "nobody said", and nobody said is not unbraced.
///
/// The pair is returned as it was answered. It is NOT reduced to one state
/// here: the engine keeps both, so a row can say which direction it is waiting
/// for and which of the two the one H0 came from.
({BraceState x, BraceState y}) columnBraceStatesOf(Project? p) {
  BraceState read(String key) {
    final int? n = p?.maybeNumber('model', key)?.round();
    if (n == 1) return BraceState.braced;
    if (n == 2) return BraceState.unbraced;
    return BraceState.unknown;
  }

  return (x: read('columnBraceX'), y: read('columnBraceY'));
}

/// The stiffness set the frame is solved with, cl. 6-1(ي) on p.6-1 and 6-2.
///
/// The project answers with `frame.stiffness`: 1 for the clause's cracked set
/// (columns 0.5 I_g, walls 0.35) and 2 for the uncracked one (0.7 and 0.7).
/// Absent, or anything else, is the cracked set - not a guess, but the clause's
/// own requirement: the analysis is asked to take cracking into account, and a
/// building being designed is cracked under service load. The uncracked set is
/// the exception and a project that wants it says so.
///
/// Read here rather than in each path, so the space frame, the plane frame and
/// the wall share cannot be solved with three different ideas of what is
/// cracked.
StiffnessFactors stiffnessOf(Project? p) {
  final int? v = p?.maybeNumber('frame', 'stiffness')?.round();
  return v == 2 ? StiffnessFactors.uncracked : StiffnessFactors.cracked;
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
  // The ends, when the caller holds them and the project does not: the footing
  // engine is handed the ends its caller stated, and a config built for it must
  // carry them rather than the project's own. Everything else about this config
  // is the project's, and a second builder is a second chance to forget a field
  // - footing_engine forgot four of them, and every footing in the app was
  // skipped with "the column has no design rows" while the bill came out zero.
  ColumnEndCase? topEndCase,
  ColumnEndCase? bottomEndCase,
  // The bar the cover is read for. The cover is a function of the largest bar
  // in the section, and the bar is a design output: the design runs, the bar it
  // chose is passed back in here, and the cover is read for that bar. A cover
  // read for the default 16 under a section built with 25 is 5 mm shallow on
  // every drawing of it.
  double largestBarMm = ColumnsConfig.defaultBarDiaMm,
}) {
  final ProjectInputs inputs = ProjectInputs(
    project: project,
    beamWidthMm: (model?.beamWidthM ?? 0.25) * 1000,
    columnLeastDimensionMm: (model?.columnSideM ?? kColumnSideM) * 1000,
    slabThicknessMm: (model?.slabThicknessM ?? kSlabThicknessM) * 1000,
  );
  final List<double>? heights = model?.storeyHeights;
  final ColumnEndCase? endCase = columnEndCaseOf(project);
  // The five conditions of cl 6-4-2, one key each. The old single flag is read
  // as the answer for any condition that has not been answered on its own, so a
  // project saved before the split keeps the answer it gave and a project that
  // answers them one at a time is read one at a time. One tick for five claims
  // is a signature the engineer cannot read back.
  final bool braceConditionsConfirmed =
      project?.maybeBool('model', 'braceConditions') ?? false;
  bool braceCondition(String key) =>
      project?.maybeBool('model', key) ?? braceConditionsConfirmed;
  final ({BraceState x, BraceState y}) braceStates =
      columnBraceStatesOf(project);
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
    coverBarMm: largestBarMm,
    // The exposure section is the engineer's answer and the cover table is read
    // through it: with no section there is no table entry, and the cover is not
    // the app's to choose. 0 is the refusal - [ColumnsConfig.missing] names it
    // and the design produces no rows - rather than the typed number standing
    // in as an answer.
    // No cover the project holds is the same refusal as no exposure section:
    // zero, and the gap names which of the two is missing.
    coverNotEntered: !coverReadiness(inputs).columnCoverEntered,
    coverMm: projectExposureSection(project) == null ||
            !coverReadiness(inputs).columnCoverEntered
        ? 0
        : (designCover(
                typedMm: coverInputs(inputs).columnMm,
                section: projectExposureSection(project),
                column: CoverColumn.general,
                fcu: fcu ?? 0,
                largestBarMm: largestBarMm,
                fireMm: designFireMm(inputs, 'column'),
              )?.mm ??
              0),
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
    topEndCase: topEndCase ?? endCase,
    bottomEndCase: bottomEndCase ?? endCase,
    // alpha at each end, when the engineer stated one: Eq [6-35]'s joint
    // stiffness, which the general route of p.6-44 needs for a pair of ends the
    // printed tables do not carry.
    alphaTop: project?.maybeNumber('column', 'alphaTop'),
    alphaBottom: project?.maybeNumber('column', 'alphaBottom'),
    baseMomentDesigned: project?.maybeBool('column', 'baseMomentDesigned'),
    // The bracing is the project's own answer, per direction and reduced to
    // the one that governs. It used to be passed by nobody at all: every
    // config took `BraceState.unknown`, every column was read from the
    // unbraced table, and with ends (1,1) that is 1.20 - the loosest cell of
    // the looser table, on a building nobody had said was unbraced.
    braceX: braceStates.x,
    braceY: braceStates.y,
    // The five conditions of cl 6-4-2, from the one line the screen asks the
    // engineer to confirm. 'Braced' is a claim about them, and the engine will
    // not take the claim without it: a direction stated braced with this line
    // unticked stays unknown.
    braceWallsConcrete: braceCondition('braceConditionWalls'),
    braceSymmetric: braceCondition('braceConditionSymmetric'),
    braceNoLargeOpenings: braceCondition('braceConditionNoLargeOpenings'),
    braceNoSuddenStiffness: braceCondition('braceConditionNoSuddenStiffness'),
    braceUniformLoads: braceCondition('braceConditionUniformLoads'),
    stiffness: stiffnessOf(project),
  );
}

/// The grades the project's materials give, for the paths that have no grade of
/// their own to pass.
({double? fcu, double? fy}) gradesOf({BuildingModel? model, Project? project}) {
  final ProjectInputs inputs = ProjectInputs(
    project: project,
    beamWidthMm: (model?.beamWidthM ?? 0.25) * 1000,
    columnLeastDimensionMm: (model?.columnSideM ?? kColumnSideM) * 1000,
    slabThicknessMm: (model?.slabThicknessM ?? kSlabThicknessM) * 1000,
  );
  final MaterialsReadiness g = materialsReadiness(inputs);
  return (fcu: g.fcu, fy: g.fy);
}

/// The column config every footing path designs with.
///
/// The footing engine designs the columns its pads stand on, and it takes that
/// design's constraint as one object. The screens, the 3D, the plate rows and
/// the seismic page each built that object from the grades alone, while the
/// reading built it with the lateral cases and the seismic flag - so one
/// footing could be designed on two different columns depending on which path
/// asked, and a project past the 60 m limit of the period formula was designed
/// on gravity on a screen and refused in the reading.
///
/// Built here once, for every caller that has a project and no design of its
/// own. A caller holding a design passes that design's own config instead: the
/// cover is read for the bar the design settled on, and only the design knows
/// that bar.
ColumnsConfig footingsColumnsConfigOf({
  BuildingModel? model,
  Project? project,
  required double? fcu,
  required double? fy,
  ColumnEndCase? topEndCase,
  ColumnEndCase? bottomEndCase,
}) {
  final LateralCases cases = lateralCasesOf(project, model: model);
  return columnsConfigOf(
    model: model,
    project: project,
    fcu: fcu,
    fy: fy,
    seismicProject: project == null ? null : seismicReportOf(project) != null,
    lateralCases: cases.cases,
    topEndCase: topEndCase,
    bottomEndCase: bottomEndCase,
  );
}
