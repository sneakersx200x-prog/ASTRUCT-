// What a model reads from the project, handed to it rather than reached for.
//
// The readers below used to hang off AppState, the interface's singleton, so a
// design that wanted the beam's cover dragged the whole app behind it. This is
// the same information as a value object: the project and the two numbers the
// cover rule needs from the building, which the app fills once when it builds
// the inputs and passes down. Nothing here reaches for a static instance, and
// nothing here calls into a design - it carries values and reads them.
import '../covers/cover_inputs.dart';
import '../tools/bar_schedule.dart' show hisBeamBottomMm, hisBeamTopMm;
import 'project.dart';

/// The values a model reads from the app, and the two lookups over them.
class ProjectInputs {
  const ProjectInputs({
    this.project,
    this.beamWidthMm = 250,
    this.columnLeastDimensionMm = 300,
  }) : supplied = true;

  /// No project open: the app's own demo values, which is what every screen
  /// showed before a project existed.
  /// Nothing was handed in. It exists for a call site that cannot take the
  /// parameter yet, and it refuses: every value it is asked for is named as
  /// missing, so a design that gets one by accident returns a refusal rather
  /// than a beam designed on the demo's numbers.
  const ProjectInputs.empty()
    : project = null,
      beamWidthMm = 250,
      columnLeastDimensionMm = 300,
      supplied = false;

  /// False only for [ProjectInputs.empty]. A design that reads an input it was
  /// not given must say so, and this is how it knows.
  final bool supplied;

  final Project? project;

  /// The beam's width in millimetres, from the building being designed.
  final double beamWidthMm;

  /// The column's least dimension in millimetres, from the same building.
  final double columnLeastDimensionMm;

  double number(String module, String key, double fallback) =>
      project?.number(module, key, fallback) ?? fallback;

  /// The project's own value, or null when the project does not hold one. Use
  /// this wherever the screen has to tell an empty field from a typed zero.
  double? maybeNumber(String module, String key) => project?.maybeNumber(module, key);

  /// A value the project holds, spelled the way the app prints it: a whole
  /// number without a decimal tail, anything else as it is.
  String text(String module, String key, Object fallback) {
    final v = project?.modules[module]?[key];
    if (v == null) return '$fallback';
    if (v is num) {
      return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    }
    return v.toString();
  }
}

class CoverReadiness {
  const CoverReadiness({
    required this.covers,
    required this.unset,
    required this.notComputed,
    required this.demo,
  });

  final CoverInputs covers;

  /// The inputs the project has not set, in words, for a strip that names them.
  /// These are inputs only: the exposure class, the aggregate, the fire period.
  final List<String> unset;

  /// The members whose cover the tables have not produced, by the name the
  /// project's keys use. A page turns each one into its own words; nothing here
  /// is printed.
  ///
  /// The four covers are not inputs. The code produces them from the exposure
  /// class, the member and the condition (جداول ٢١-٢ to ٢٣-٢) and from the fire
  /// period and the beam's width (جدول ٢-٢٦), and the reader that does it is
  /// being written. Until it lands this list holds every member, and a page
  /// prints these words where a cover would go: a placeholder printed as a
  /// cover is an invented number in the shape of a real one.
  final List<String> notComputed;

  /// True when no project is open, so the values are the app's own.
  final bool demo;

  /// True when every member's cover came from the tables.
  bool get coversComputed => notComputed.isEmpty;

  bool get complete => unset.isEmpty;
}

/// The beam's cover, from the cover module the cover card writes.
CoverInputs coverInputs(ProjectInputs i) => coverReadiness(i).covers;

/// The cover the tables produced for this project's columns, or null when they
/// have produced none.
///
/// The number is the durability reader's, not a field on a screen: the cover is
/// produced from the exposure class, the member and the condition, and a manual
/// 25 mm is a cover for another building. Zero in the project means the tables
/// have not been read yet, and null is what the engine refuses on.
double? columnCoverFrom(ProjectInputs inputs) {
  final double read = coverInputs(inputs).durabilityCoverMm;
  return read > 0 ? read : null;
}

CoverReadiness coverReadiness(ProjectInputs i) {
  final a = i;
  final p = a.project;
  final unset = <String>[];

  /// A value the project holds, or null when it holds none. The placeholder is
  /// only ever used to keep a number in the field: with a project open and the
  /// value missing, the key is named in [unset] and the screens refuse.
  double read(String key, double placeholder, String label) {
    if (!i.supplied) {
      unset.add(label);
      return placeholder;
    }
    if (p == null) return placeholder; // demo building: the app's values
    final v = p.value<num>('cover', key)?.toDouble();
    if (v == null || v <= 0) {
      unset.add(label);
      return placeholder;
    }
    return v;
  }

  // Exposure and aggregate decide the cover, so a guessed one is a guessed
  // requirement: a project that has not chosen them gets no cover verdict.
  String choice(String key, String fallback, String label) {
    if (!i.supplied) {
      unset.add(label);
      return fallback;
    }
    if (p == null) return fallback;
    final v = p.value<String>('cover', key);
    if (v == null || v.isEmpty) {
      unset.add(label);
      return fallback;
    }
    return v;
  }

  /// A number the project holds, or the placeholder when it holds none. Used
  /// for the values that are neither inputs nor computed covers - the slab's
  /// thickness, which is the building's - so they are not named as missing.
  double plain(String key, double placeholder) =>
      p?.value<num>('cover', key)?.toDouble() ?? placeholder;

  final exposureName = choice('exposure', 'carbonation', 'exposure class');
  final aggregateName = choice('aggregate', 'carbonate', 'aggregate type');

  final covers = CoverInputs(
    // Placeholders. The four covers are what the tables produce, and no table
    // has produced one yet: a page prints [notComputed] instead of these, and
    // the numbers are here only so an engine call stays callable. The manual
    // keys they used to be read from (`cover.slab`, `cover.beam`, ...) were
    // inputs the code should compute, and a value typed there is not a cover.
    slabMm: 20,
    beamMm: 25,
    columnMm: 25,
    footingMm: 50,
    fireHours: read('fireHours', 2, 'fire period'),
    slabThicknessMm: plain('slabThickness', 140),
    slabPlasterMm: a.number('cover', 'slabPlaster', 0),
    beamPlasterMm: a.number('cover', 'beamPlaster', 0),
    columnPlasterMm: a.number('cover', 'columnPlaster', 0),
    footingPlasterMm: a.number('cover', 'footingPlaster', 0),
    // The beam's width is the beam's own and its case is continuous, because
    // the frame is solved as a continuous line: جدول ٢-٢٦ reads them, it is not
    // fed by a selection on a screen.
    // The project's beam width, read from the same model the screens design
    // from, not a default model's 250 mm.
    beamWidthMm: i.beamWidthMm,
    // The column's own least dimension, from the geometry the project is
    // designing, not a 300 mm placeholder: the code's minimum is computed from
    // the table (columnMinimumLeastDimensionMm), never assumed here.
    columnLeastDimensionMm:
        p?.value<num>('cover', 'columnLeast')?.toDouble() ??
        a.columnLeastDimensionMm,
    durabilityCoverMm: a.number('cover', 'durability', 0),
    prestressed: a.text('cover', 'prestressed', 'false') == 'true',
    exposure: ExposureClass.values.firstWhere(
      (e) => e.name == exposureName,
      orElse: () => ExposureClass.carbonation,
    ),
    aggregateSizeMm: a.number('cover', 'aggregateSize', 20),
    aggregate: AggregateType.values.firstWhere(
      (t) => t.name == aggregateName,
      orElse: () => AggregateType.carbonate,
    ),
    beamContinuous: true,
  );
  return CoverReadiness(
    covers: covers,
    unset: unset,
    // Emptied by the durability reader: `durabilityCoverFor(exposure, member,
    // condition)` is what produces the four numbers, and nothing produces them
    // yet.
    notComputed: const <String>['slab', 'beam', 'column', 'footing'],
    demo: p == null && i.supplied,
  );
}

class MaterialsReadiness {
  const MaterialsReadiness({
    required this.fcu,
    required this.fy,
    this.barDiaMm,
    required this.unset,
    required this.demo,
  });

  final double? fcu, fy;

  /// The main bar diameter the project states, from the field beside the two
  /// grades. Null when it is not entered. Additive: [complete] still answers
  /// for the two grades, so nothing that refused before refuses now.
  final double? barDiaMm;
  final List<String> unset;

  /// True when no project is open and the values are the app's own.
  final bool demo;

  bool get complete => fcu != null && fy != null;
}

/// The project's own loads, computed from the values on the loads screen.
///
/// Every input the loads engine needs is stored by key; an unset one falls back
/// to the sheet's reference value, which is what the loads screen itself shows
/// before anything is typed. Null when the engine cannot be built at all.
///
/// This exists so a screen can ask the project what its service-to-factored
/// ratio is, instead of carrying the number the sheet gave on one project.

class DemoMaterials {
  const DemoMaterials._();

  static const double fcu = 30;
  static const double fy = 400;
  static const double coverMm = 20;
  static const double barMm = 10;
}

/// The effective length factor the project states by hand, `Inputs!C106`, or
/// null when the tables decide it.
///
/// The sheet carries this number with a source beside it (`Inputs!C140`), and
/// the column engine designs on it rather than on the end-case pair: a factor
/// the engineer stated is his, and one below the table is marked, not refused.
double? columnKeManual(ProjectInputs i) {
  final double? v = i.project?.value<num>('column', 'ke')?.toDouble();
  if (v == null || !v.isFinite || v <= 0) return null;
  return v;
}

MaterialsReadiness materialsReadiness(ProjectInputs i) {
  final p = i.project;
  if (p == null) {
    // No project, no grades. This used to hand back the app's own 30/400 with
    // demo: true, and a screen that did not read the flag designed a column, a
    // footing and a pile cap for a building nobody had entered - the numbers
    // looked plausible and nothing on the page said which building they were
    // for. A flag nobody reads is not a disclosure: the values are absent, and
    // the screen names them.
    return const MaterialsReadiness(
      fcu: null,
      fy: null,
      unset: ['f_cu', 'f_y'],
      demo: true,
    );
  }
  final fcu = p.value<num>('slab', 'fcu')?.toDouble();
  final fy = p.value<num>('slab', 'fy')?.toDouble();
  final barDia = p.value<num>('slab', 'barDia')?.toDouble();
  return MaterialsReadiness(
    fcu: fcu,
    fy: fy,
    barDiaMm: barDia != null && barDia > 0 ? barDia : null,
    unset: [
      if (fcu == null || fcu <= 0) 'f_cu',
      if (fy == null || fy <= 0) 'f_y',
    ],
    demo: false,
  );
}

/// The beam's two bar diameters: the project's own when it holds them, the
/// sheet's value when it does not.
///
/// The design and the schedule used to read the diameter from two places - the
/// design from BeamDesignInputs' own 16, the schedule from hisBeamTopMm (12) -
/// so the card designed at one diameter and printed the other. One function per
/// layer, called by both, is the only way a page can carry one number.
/// The beam's bar, from the project when it has one and from the sheet's own
/// diameter when it has not: the drawing was built on that, and the note beside
/// it names it as the sheet's, not the project's.
double _beamBarMm(ProjectInputs i, String key, double sheetMm) {
  final v = i.project?.value<num>('beam', key)?.toDouble();
  if (v != null && v > 0) return v;
  return sheetMm;
}

double beamBottomBarMm(ProjectInputs i) =>
    _beamBarMm(i, 'beamBottomBarMm', hisBeamBottomMm.first);

double beamTopBarMm(ProjectInputs i) =>
    _beamBarMm(i, 'beamTopBarMm', hisBeamTopMm.first);

