// The building's wall inputs, in one place.
//
// The wall engine was written and nothing called it: no screen, no config, no
// caller. A wall designed from numbers nobody entered is a wall for another
// building, so every input here is read from the project and a missing one
// stays missing - the caller refuses by name rather than designing on a
// default.

import '../../input/tools/number_input.dart' show finiteNum;
import '../../input/covers/cover_table.dart'
    show CoverColumn, designCoverOrNull;
import '../../input/covers/durability_table.dart'
    show projectDurabilityCondition;
import '../../input/project/crack_section.dart';
import '../../input/project/project_inputs.dart'
    show ProjectInputs, designFireMm;
import '../../input/project/project.dart';
import '../../input/tools/crack_width.dart' show ExposureSection;
import '../column/column_engine.dart';
import '../column/column_bar_of.dart';
import '../column/columns_config_of.dart';
import '../model/building_model.dart';

/// A number the engine can read, or null.
///
/// `double.tryParse('NaN')` is NaN and `double.tryParse('Infinity')` is
/// Infinity: the project keeps both as numbers, and neither is one. A field
/// holding one is not entered, and it reads here as null so the refusal names
/// it - the same reading the screens make with `parseFinite`.
///
/// Measured on the walls page before this, on 1abf35c4d: 19 wall inputs, none
/// refused by name. Six took the page down with `Infinity or NaN toInt`, and
/// thirteen designed a wall on NaN - one of them printing `NaN kN` under the
/// shear the reader is checking.
double? finiteOf(Object? v) => finiteNum(v is num ? v : null);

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
    this.frameReason,
    this.designByWall = const <String, WallDesignInputs>{},
    this.loadsByWall = const <String, WallLoads>{},
  });

  final double? fcu, fy, fcd, dc, dcs, ka, cbd, coverMm;

  /// Why the column bar could not be read, when it could not: the frame refuses
  /// to solve a building whose beam lines carry no design, and that refusal is
  /// a fact about this project. The wall waits for the bar and the page says
  /// which, instead of the exception reaching the screen as a crash.
  final String? frameReason;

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

  /// The loads the analysis puts on each wall, by wall id.
  ///
  /// They are read here rather than on the [WallNode] because the project is
  /// where the walls page writes them, and the page, the plate and the bar
  /// schedule each built their own wall list before this: the plate and the
  /// schedule carried no loads at all, so the same wall was designed for shear
  /// on one screen and for none on another. One reader, one answer.
  final Map<String, WallLoads> loadsByWall;

  /// One wall's design inputs, or the empty set for a wall with none entered.
  WallDesignInputs designOf(String wallId) =>
      designByWall[wallId] ?? const WallDesignInputs();

  /// One wall's loads, or the empty set for a wall nobody has loaded.
  WallLoads loadsOf(String wallId) => loadsByWall[wallId] ?? const WallLoads();

  /// What is missing, by name, in the order the design reads it. The names are
  /// dictionary keys, not sentences: the refusal is printed in Arabic on an
  /// Arabic page, and an English word inside it is the one failure a reader
  /// sees at once.
  List<String> get missing => <String>[
        if (fcu == null) 'fcu',
        if (fy == null) 'fy',
        if (fcd == null) 'fcd',
        if (dc == null) 'dc',
        if (dcs == null) 'dcs',
        if (ka == null) 'ka',
        if (cbd == null) 'cbd',
        // Two different fields, and the refusal names the one that is missing.
        // It said 'cover' for both, so a project whose exposure section was
        // never chosen was told to enter a cover it had already entered, and
        // the wall page was a dead end: a refusal with no way to answer it is
        // a page that never computes.
        // The words are the field's own label, and they carry the screen it
        // is on: a refusal that names the item and not the place is a dead end
        // on a page with no door to the field.
        if (coverMm == null && exposureSection == null)
          'Exposure condition, Table 4-11 — on the Inputs screen, in the cover card',
        if (coverMm == null && exposureSection != null)
          'the cover — on the Inputs screen, in the cover card',
        if (verticalBarMm == null) 'vertical bar',
        if (verticalSpacingMm == null) 'vertical spacing',
        if (horizontalBarMm == null) 'horizontal bar',
        if (horizontalSpacingMm == null) 'horizontal spacing',
        if (rhoPct == null) 'steel ratio',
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
  final double? fcu = finiteOf(project?.value<num>('slab', 'fcu'));
  final double? fy = finiteOf(project?.value<num>('slab', 'fy'));
  final ColumnsConfig columns = columnsConfigOf(
    model: model,
    project: project,
    fcu: fcu,
    fy: fy,
  );
  double? columnBar;
  String? frameReason;
  try {
    columnBar = columnBarFor(project, model);
  } catch (e) {
    // A crash is not a refusal: the engine's own sentence is carried out of
    // here and printed on the wall's page, and the wall is refused by name.
    frameReason = e is StateError ? e.message : '$e';
    columnBar = null;
  }
  final double? verticalBarMm =
      finiteOf(project?.value<num>('walls', 'verticalBarMm'));
  // The cover the wall is designed with, read from the key a screen writes.
  //
  // `coverInputs` answers the calculator's cover row, and its own read falls
  // back to the placeholder 25 mm when the project holds no cover - a number
  // that passes every minimum and belongs to nobody's building. The wall does
  // not design on it: the typed cover is the project's `cover/column`, and a
  // project without one refuses by name.
  //
  // The wall has no cover key of its own, and it does not need one: the sheet's
  // Walls C8 prints cov_w with the note that it defaults to the column cover
  // cov_c, so one cover for the building is the sheet's own rule and the wall
  // reads the column's.
  final double? typedCoverMm = finiteOf(project?.value<num>('cover', 'column'));
  final ExposureSection? exposureSection = projectExposureSection(project);
  return WallInputsOfProject(
    frameReason: frameReason,
    fcu: fcu,
    fy: fy,
    // The code's design strength, the same 0.67 f_cu / 1.5 the beams are
    // designed on: one formula, one place it is written.
    fcd: fcu == null ? null : 0.67 * fcu / 1.5,
    // The column's longitudinal bar, from the column design that chose it -
    // not the config's stated value, which is null when nobody states one.
    // `columnBarFor` runs the design once and caches it against the project's
    // write count; 0 is "no column design", and null here makes the walls
    // refuse by name (`dc` is in `missing`).
    // The design's bar when there is a design, and the bar typed on the walls
    // page when there is not: a refusal with no way to answer it is a dead
    // page, and a project whose columns are not designed yet still has walls to
    // detail. The design wins when it exists - it is the number the column is
    // built with.
    dc: columnBar ?? finiteOf(project?.value<num>('walls', 'dc')),
    dcs: columns.stirrupDiaMm,
    ka: finiteOf(project?.value<num>('walls', 'ka')),
    cbd: finiteOf(project?.value<num>('walls', 'cbd')),
    // The cover the wall is designed with: the card's number raised to
    // جدول (٤-١٣) ص.٤-٧٢ in the walls-and-solid-slabs column for the project's
    // section, and to the wall's vertical bar. The calculator's own cover row
    // keeps checking the sheet's 25 mm against the same table, so the row still
    // says when the typed number is short.
    // A cover typed as a number that is not one is not a cover: it reads as
    // not entered, and the refusal names it rather than raising the design to
    // a NaN the table below cannot compare. And a cover with no exposure
    // section behind it is not a cover either: designCoverOrNull answers null
    // where the old read answered the typed number, which the table allows for
    // section 1 at f_cu > 25 and for nothing else.
    // The same four floors every other member is designed on: the typed cover,
    // جدول (٤-١٣) for the project's section, the environment's own table, and
    // the fire clause at the project's period. This read passed the first two
    // and left `fireMm` and `durabilityMm` at their defaults of zero, so a wall
    // was designed on 25 mm while the cover card, the slabs and the stairs
    // designed the same building on 40.
    coverMm: typedCoverMm == null || exposureSection == null
        ? null
        : designCoverOrNull(
            typedMm: typedCoverMm,
            section: exposureSection,
            column: CoverColumn.wallsAndSolidSlabs,
            fcu: fcu ?? 0,
            largestBarMm: verticalBarMm ?? 0,
            fireMm: designFireMm(ProjectInputs(project: project), 'column'),
            durabilityMm:
                projectDurabilityCondition(project)?.coverMm(
                  prestressed:
                      project?.value<String>('cover', 'prestressed') == 'yes' ||
                      project?.value<String>('cover', 'prestressed') == 'true',
                ) ??
                0,
          )?.mm,
    exposureSection: exposureSection,
    verticalBarMm: verticalBarMm,
    verticalSpacingMm:
        finiteOf(project?.value<num>('walls', 'verticalSpacingMm')),
    horizontalBarMm: finiteOf(project?.value<num>('walls', 'horizontalBarMm')),
    horizontalSpacingMm:
        finiteOf(project?.value<num>('walls', 'horizontalSpacingMm')),
    rhoPct: finiteOf(project?.value<num>('walls', 'rhoPct')),
    designByWall: _designByWall(project),
    loadsByWall: _loadsByWall(project),
  );
}

/// The loads the walls page wrote for each wall, by wall id.
///
/// A wall with no entry has no loads, which is not a zero: the row that needs
/// the shear says it was not entered rather than comparing it with nothing.
Map<String, WallLoads> _loadsByWall(Project? project) {
  final Object? raw = project?.modules['walls']?['loads'];
  if (raw is! Map) return const <String, WallLoads>{};
  final Map<String, WallLoads> out = <String, WallLoads>{};
  for (final MapEntry<Object?, Object?> e in raw.entries) {
    if (e.value is! Map) continue;
    final Map<String, dynamic> one = (e.value as Map).cast<String, dynamic>();
    // A per-wall number that is not a number reads as not entered: the row that
    // needs it then says so, and `support`/`bracing` never reach `.toInt()` on
    // a NaN - the call that took the page down.
    double? d(Object? v) => finiteOf(v);
    final Object? seismic = one['seismic'];
    out['${e.key}'] = WallLoads(
      qUKn: d(one['qU']),
      puKn: d(one['pu']),
      m2Knm: d(one['m2']),
      m1Knm: d(one['m1']),
      seismicWall: seismic is bool ? seismic : null,
    );
  }
  return out;
}

/// What the analysis puts on one wall, as the project holds it.
///
/// Every field is null until it is entered, and null is not zero: a wall with
/// no shear entered is a wall whose shear check has nothing to compare, not a
/// wall with no shear.
class WallLoads {
  const WallLoads({
    this.qUKn,
    this.puKn,
    this.m2Knm,
    this.m1Knm,
    this.seismicWall,
  });

  final double? qUKn;
  final double? puKn;
  final double? m2Knm;
  final double? m1Knm;

  /// cl 6-8-1: null when nobody has said, which is not the same as false.
  final bool? seismicWall;

  bool get isEmpty =>
      qUKn == null &&
      puKn == null &&
      m2Knm == null &&
      m1Knm == null &&
      seismicWall == null;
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
    double? d(Object? v) => finiteOf(v);
    out['${e.key}'] = WallDesignInputs(
      lfMm: d(one['lf']),
      k: d(one['k']),
      support: d(one['support'])?.toInt(),
      bracing: d(one['bracing'])?.toInt(),
    );
  }
  return out;
}
