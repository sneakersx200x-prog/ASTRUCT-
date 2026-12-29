// The building's wall inputs, in one place.
//
// The wall engine was written and nothing called it: no screen, no config, no
// caller. A wall designed from numbers nobody entered is a wall for another
// building, so every input here is read from the project and a missing one
// stays missing - the caller refuses by name rather than designing on a
// default.

import '../../input/project/project_inputs.dart';
import '../../input/covers/cover_table.dart' show CoverColumn, designCover;
import '../../input/project/crack_section.dart';
import '../../input/project/project.dart';
import '../../input/tools/crack_width.dart' show ExposureSection;
import '../column/column_engine.dart';
import '../column/columns_config_of.dart';
import '../model/building_model.dart';

/// What a wall design needs, read from the project.
///
/// The grades and the covers are the project's own, from the same config the
/// columns are designed on - d_c and d_cs are the column's bar and stirrup, as
/// the wall engine's d' = cover + d_cs + d_c/2 says. k_a and cb_d are the
/// code's coefficients and nothing in the app carries them yet: they are read
/// from the project's `walls` module and are null until someone enters them.
class WallInputsOfProject {
  const WallInputsOfProject({
    required this.fcu,
    required this.fy,
    required this.fcd,
    required this.dc,
    required this.dcs,
    required this.ka,
    required this.cbd,
    required this.coverMm,
    required this.verticalBarMm,
    required this.verticalSpacingMm,
    required this.horizontalBarMm,
    required this.horizontalSpacingMm,
    required this.rhoPct,
    required this.exposureSection,
    this.designByWall = const <String, WallDesignInputs>{},
  });

  final double? fcu, fy, fcd, dc, dcs, ka, cbd, coverMm;

  /// The project's exposure section, جدول (٤-١١) p.4-68. Null when the project
  /// holds none, and then the wall's cover row says which input it waits for
  /// rather than reading a chapter-4 cell nobody chose.
  final ExposureSection? exposureSection;
  final double? verticalBarMm, verticalSpacingMm;
  final double? horizontalBarMm, horizontalSpacingMm;

  /// The steel ratio the wall is asked to carry, per cent. The engine lifts the
  /// 6-5 minimum and the seismic floor to it, and a wall without it has no
  /// vertical area to place.
  final double? rhoPct;

  /// The wall-level design inputs, by wall id: Lf, k, the support case and the
  /// bracing class. They are per wall because two walls of one building are not
  /// in the same support case, and they are null until entered: the code does
  /// not let the numbers decide any of them, so a default here would be a
  /// building nobody chose.
  final Map<String, WallDesignInputs> designByWall;

  /// One wall's design inputs, or the empty set for a wall with none entered.
  WallDesignInputs designOf(String wallId) =>
      designByWall[wallId] ?? const WallDesignInputs();

  /// What is missing, by name, in the order the design reads it.
  List<String> get missing => <String>[
        if (fcu == null) 'fcu',
        if (fy == null) 'fy',
        if (fcd == null) 'fcd',
        if (dc == null) 'dc',
        if (dcs == null) 'dcs',
        if (ka == null) 'ka',
        if (cbd == null) 'cbd',
        if (coverMm == null) 'cover',
        if (verticalBarMm == null) 'the vertical bar',
        if (verticalSpacingMm == null) 'the vertical spacing',
        if (horizontalBarMm == null) 'the horizontal bar',
        if (horizontalSpacingMm == null) 'the horizontal spacing',
        if (rhoPct == null) 'the steel ratio',
      ];
}

/// One wall's design inputs, as the engine reads them: Lf (mm), k from Eq 6-56,
/// the support case (1 = more than one horizontal support, 2 = a single one)
/// and the bracing class (1 = restrained at both ends, 2 = free to rotate).
///
/// Every one of them is a choice the numbers cannot make, so all four are null
/// until the engineer enters them, and the row that needs one says so.
class WallDesignInputs {
  const WallDesignInputs({this.lfMm, this.k, this.support, this.bracing});

  final double? lfMm;
  final double? k;
  final int? support;
  final int? bracing;
}

/// The project's wall inputs, or the ones it does not hold left null.
WallInputsOfProject wallsInputsOf(Project? project, BuildingModel? model) {
  final double? fcu = project?.value<num>('slab', 'fcu')?.toDouble();
  final double? fy = project?.value<num>('slab', 'fy')?.toDouble();
  final ColumnsConfig columns = columnsConfigOf(
    model: model,
    project: project,
    fcu: fcu,
    fy: fy,
  );
  final ProjectInputs inputs = ProjectInputs(project: project);
  return WallInputsOfProject(
    fcu: fcu,
    fy: fy,
    // The code's design strength, the same 0.67 f_cu / 1.5 the beams are
    // designed on: one formula, one place it is written.
    fcd: fcu == null ? null : 0.67 * fcu / 1.5,
    dc: columns.barDiaMm,
    dcs: columns.stirrupDiaMm,
    ka: project?.value<num>('walls', 'ka')?.toDouble(),
    cbd: project?.value<num>('walls', 'cbd')?.toDouble(),
    // The cover the wall is designed with: the card's number raised to
    // جدول (٤-١٣) ص.٤-٧٢ in the walls-and-solid-slabs column for the project's
    // section, and to the wall's vertical bar. The calculator's own cover row
    // keeps checking the sheet's 25 mm against the same table, so the row still
    // says when the typed number is short.
    coverMm: designCover(
      typedMm: coverInputs(inputs).columnMm,
      section: projectExposureSection(project),
      column: CoverColumn.wallsAndSolidSlabs,
      fcu: fcu ?? 0,
      largestBarMm:
          project?.value<num>('walls', 'verticalBarMm')?.toDouble() ?? 0,
    ).mm,
    exposureSection: projectExposureSection(project),
    verticalBarMm: project?.value<num>('walls', 'verticalBarMm')?.toDouble(),
    verticalSpacingMm:
        project?.value<num>('walls', 'verticalSpacingMm')?.toDouble(),
    horizontalBarMm:
        project?.value<num>('walls', 'horizontalBarMm')?.toDouble(),
    horizontalSpacingMm:
        project?.value<num>('walls', 'horizontalSpacingMm')?.toDouble(),
    rhoPct: project?.value<num>('walls', 'rhoPct')?.toDouble(),
    designByWall: _designByWall(project),
  );
}

/// The wall-level design inputs the project holds, by wall id. A wall with none
/// entered has no entry, which the caller reads as every field null.
Map<String, WallDesignInputs> _designByWall(Project? project) {
  final Object? raw = project?.modules['walls']?['design'];
  if (raw is! Map) return const <String, WallDesignInputs>{};
  final Map<String, WallDesignInputs> out = <String, WallDesignInputs>{};
  for (final MapEntry<Object?, Object?> e in raw.entries) {
    if (e.value is! Map) continue;
    final Map<String, dynamic> one = (e.value as Map).cast<String, dynamic>();
    double? d(Object? v) => (v as num?)?.toDouble();
    out['${e.key}'] = WallDesignInputs(
      lfMm: d(one['lf']),
      k: d(one['k']),
      support: d(one['support'])?.toInt(),
      bracing: d(one['bracing'])?.toInt(),
    );
  }
  return out;
}
