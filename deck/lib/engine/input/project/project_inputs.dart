// What a model reads from the project, handed to it rather than reached for.
//
// The readers below used to hang off AppState, the interface's singleton, so a
// design that wanted the beam's cover dragged the whole app behind it. This is
// the same information as a value object: the project and the two numbers the
// cover rule needs from the building, which the app fills once when it builds
// the inputs and passes down. Nothing here reaches for a static instance, and
// nothing here calls into a design - it carries values and reads them.
import '../covers/cover_inputs.dart';
import '../dimensions.dart';
import '../tools/bar_schedule.dart' show hisBeamBottomMm, hisBeamTopMm;
import 'project.dart';
import '../covers/durability_table.dart';
import 'crack_section.dart';

/// The values a model reads from the app, and the two lookups over them.
class ProjectInputs {
  const ProjectInputs({
    this.project,
    this.beamWidthMm,
    this.columnLeastDimensionMm,
    this.slabThicknessMm,
  }) : supplied = true;

  /// No project open: the app's own demo values, which is what every screen
  /// showed before a project existed.
  /// Nothing was handed in. It exists for a call site that cannot take the
  /// parameter yet, and it refuses: every value it is asked for is named as
  /// missing, so a design that gets one by accident returns a refusal rather
  /// than a beam designed on the demo's numbers.
  const ProjectInputs.empty()
    : project = null,
      beamWidthMm = null,
      columnLeastDimensionMm = null,
      slabThicknessMm = null,
      supplied = false;

  /// False only for [ProjectInputs.empty]. A design that reads an input it was
  /// not given must say so, and this is how it knows.
  final bool supplied;

  final Project? project;

  /// The beam's width in millimetres, from the building being designed.
  ///
  /// Null means "read it from the project", the same rule as the slab's
  /// thickness: the width lives at `model/beamWidthM`, the key the model is
  /// built from, so a schedule or a screen that holds only a project reads the
  /// beam that is being poured instead of the app's 250.
  final double? beamWidthMm;

  /// The column's least dimension in millimetres, read the same way from
  /// `model/columnSideM`.
  final double? columnLeastDimensionMm;

  /// The beam's width in millimetres: the number handed in, or the project's.
  double get beamWidthOf =>
      beamWidthMm ??
      (project?.maybeNumber('model', 'beamWidthM') ?? kBeamWidthM) * 1000;

  /// The column's least dimension in millimetres, the same way.
  double get columnLeastDimensionOf =>
      columnLeastDimensionMm ??
      (project?.maybeNumber('model', 'columnSideM') ?? kColumnSideM) * 1000;

  /// The slab's thickness in millimetres, from the same building. The cover
  /// rule takes it: a cover chosen for a 140 mm slab is not the cover of a
  /// 250 mm one, and the rule used to read a 140 of its own while the design
  /// read the building's.
  ///
  /// Null means "read it from the project", which is what every call site that
  /// only holds a project needs: the thickness lives at `model/slabThicknessM`,
  /// the same key the model itself is built from, so a caller with no model in
  /// hand still gets the slab that is being poured.
  final double? slabThicknessMm;

  /// The slab's thickness in millimetres: the number handed in, or the
  /// project's own, or the app's opening value when there is no project.
  ///
  /// The project's own is `slab/thickness` first - the key the slab page
  /// writes - and only then `model/slabThicknessM`. Reading the model key alone
  /// meant the cover design measured every project against 140 mm: a 90 mm slab
  /// passed the fire table's 100 mm floor, and a 160 mm slab failed the 150 mm
  /// floor it clears. The two keys are read in that order and not as one,
  /// because the page is what the engineer typed and the model key is a copy.
  double get slabThicknessOf {
    if (slabThicknessMm != null) return slabThicknessMm!;
    // The page's key is millimetres and the model's is metres, which is why
    // they are read one at a time and not folded into one expression: folding
    // them multiplied a typed 90 by 1000 and made a 90 mm slab 90 metres.
    final double? typedMm = project?.maybeNumber('slab', 'thickness');
    if (typedMm != null && typedMm > 0) return typedMm;
    return (project?.maybeNumber('model', 'slabThicknessM') ??
            kSlabThicknessM) *
        1000;
  }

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
    required this.demo,
    this.columnCoverEntered = true,
    this.beamCoverEntered = true,
  });

  final CoverInputs covers;

  /// Whether the project holds the cover itself, per member.
  ///
  /// The placeholder in [covers] keeps a number in the field; it is not the
  /// building's number, and a design that reads it is a design on the app's
  /// default. [unset] names the gap in words for a strip; a design needs the
  /// answer as a value, and matching on the words is a second reader of a
  /// sentence written for a reader. These two are that value.
  ///
  /// True with no project open: the demo building's numbers are the app's own
  /// on purpose, and refusing it would leave the app with nothing to show.
  final bool columnCoverEntered, beamCoverEntered;

  /// The values the project has not set, in words, for a strip that names them.
  final List<String> unset;

  /// True when no project is open, so the values are the app's own.
  final bool demo;

  bool get complete => unset.isEmpty;
}

/// The beam's cover, from the cover module the cover card writes.
CoverInputs coverInputs(ProjectInputs i) => coverReadiness(i).covers;

/// The fire cover the design takes as a floor, mm.
///
/// Zero when the project has not entered a fire period. The cover module's own
/// `fireHours` falls back to 2 so the card can print something, and that
/// fallback is exactly what a design must not read: raising every column's
/// cover by 15 mm on a period nobody entered is a design decision made by a
/// default. No period, no fire floor, and the row says which field is missing.
double designFireMm(ProjectInputs i, String key) {
  final num? hours = i.project?.value<num>('cover', 'fireHours');
  if (hours == null || hours <= 0) return 0;
  for (final CoverField f in coverInputs(i).fields) {
    // A row the tables do not print at this period, or one the project has not
    // chosen the aggregate or the support for, is not a floor of zero: it is a
    // floor nobody has read, and the design takes none rather than the app's
    // default dressed as the building's.
    if (f.key == key) return f.fireValueTranscribed ? f.fireCoverOrZero : 0;
  }
  return 0;
}

CoverReadiness coverReadiness(ProjectInputs i) {
  final a = i;
  final p = a.project;
  final unset = <String>[];

  /// A value the project holds, or null when it holds none. The placeholder is
  /// only ever used to keep a number in the field: with a project open and the
  /// value missing, the key is named in [unset] and the screens refuse.
  /// The same read, in a module that is not `cover`.
  ///
  /// The footing's cover is typed on the footings page, which writes the
  /// `footings` module, and the pile cap design reads it there. This rule read
  /// `cover/footing` instead - a key no screen writes - so the cover the
  /// engineer typed reached his footing design and never reached the cover
  /// comparison.
  double readIn(String module, String key, double placeholder, String label) {
    if (!i.supplied) {
      unset.add(label);
      return placeholder;
    }
    if (p == null) return placeholder; // demo building: the app's values
    final v = p.value<num>(module, key)?.toDouble();
    if (v == null || v <= 0) {
      unset.add(label);
      return placeholder;
    }
    return v;
  }

  double read(String key, double placeholder, String label) =>
      readIn('cover', key, placeholder, label);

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

  final aggregateName = choice('aggregate', 'carbonate', 'aggregate type');

  // The three choices that move a fire row. A project that has not made one
  // leaves it unset rather than borrowing the app's carbonate, continuous,
  // reinforced default: the default is five millimetres lighter on a siliceous
  // slab, and it is silent.
  /// The plaster a member carries, by the name the screen writes. A member
  /// with no entry has none: the rule then adds nothing, which is what the app
  /// did for every member until the field existed.
  PlasterType plasterOf(String member) {
    final String? name = p?.value<String>('cover', '${member}PlasterType');
    for (final PlasterType t in PlasterType.values) {
      if (t.name == name) return t;
    }
    return PlasterType.none;
  }

  bool chosen(String key) {
    if (!i.supplied) return false;
    final v = p?.value<Object>('cover', key);
    return v != null && '$v'.isNotEmpty;
  }

  // The two sizes the cover rule takes from the building. They are named here
  // when the project holds none, the same way a missing cover is: 250 and 300
  // were placeholders that passed every minimum, so the card went green on a
  // building whose beam and column had never been sized.
  if (i.beamWidthOf <= 0) unset.add('the beam width');
  if (i.columnLeastDimensionOf <= 0) unset.add('the column dimension');

  // The three sizes the cover rule reads from the building. Each falls back to
  // the app's opening value when neither the caller nor the project has one,
  // and that fallback is named here: a cover chosen on a 140 mm slab the
  // project never stated is a cover for a slab nobody described.
  if (i.slabThicknessMm == null &&
      p != null &&
      p.maybeNumber('model', 'slabThicknessM') == null) {
    unset.add('the slab thickness');
  }
  if (i.beamWidthMm == null &&
      p != null &&
      p.maybeNumber('model', 'beamWidthM') == null) {
    unset.add('the beam width');
  }
  if (i.columnLeastDimensionMm == null &&
      p != null &&
      p.maybeNumber('model', 'columnSideM') == null) {
    unset.add('the column dimension');
  }

  final covers = CoverInputs(
    aggregateKnown: chosen('aggregate'),
    beamSupportKnown: chosen('beamSupport'),
    prestressedKnown: chosen('prestressed'),
    slabMm: read('slab', 20, 'slab cover'),
    beamMm: read('beam', 25, 'beam cover'),
    columnMm: read('column', 25, 'column cover'),
    footingMm: readIn('footings', 'cover', 50, 'footing cover'),
    fireHours: read('fireHours', 2, 'fire period'),
    slabPlasterMm: a.number('cover', 'slabPlaster', 0),
    beamPlasterMm: a.number('cover', 'beamPlaster', 0),
    columnPlasterMm: a.number('cover', 'columnPlaster', 0),
    footingPlasterMm: a.number('cover', 'footingPlaster', 0),
    // The type decides whether the thickness above counts at all, and the note
    // on p 2-41 gives each one its own cap: cement mortar counts at 0.6 of its
    // thickness, the lightweight insulating layer at the same 0.6 capped at
    // 25 mm. Neither the type nor the thickness had a screen, so
    // `plasterEquivalentMm` was zero on every project and the cover comparison
    // counted a plaster the workbook counts.
    slabPlasterType: plasterOf('slab'),
    beamPlasterType: plasterOf('beam'),
    columnPlasterType: plasterOf('column'),
    footingPlasterType: plasterOf('footing'),
    // The beam's width is the beam's own and its case is continuous, because
    // the frame is solved as a continuous line: جدول ٢-٢٦ reads them, it is not
    // fed by a selection on a screen.
    // The project's beam width, read from the same model the screens design
    // from, not a default model's 250 mm.
    beamWidthMm: i.beamWidthOf,
    // The column's own least dimension, from the geometry the project is
    // designing, not a 300 mm placeholder: the code's minimum is computed from
    // the table (columnMinimumLeastDimensionMm), never assumed here.
    //
    // `cover/columnLeast` used to be read here first, and no screen in the app
    // writes it: a dead key overriding the live one, so the check ran on
    // whatever the fallback held. The key is not a cover either - it is the
    // column's least section dimension, 200 to 450 mm in جدول ٢-٢٨ - so a
    // screen writing a cover into it would have been wrong twice.
    columnLeastDimensionMm: a.columnLeastDimensionOf,
    // The slab's own thickness, from the building the design is running on.
    // The rule used to read `cover/slabThickness` with a 140 of its own, and no
    // screen in the app writes that key: a dead key overriding the live
    // number, so the cover was chosen for a 140 mm slab whatever was poured.
    slabThicknessMm: i.slabThicknessOf,
    // The environment's cover comes from the condition the project chose,
    // read off tables (2-21) to (2-23) with its own prestressed column. It used
    // to come from `cover/durability`, a bare number no screen wrote, so the
    // card's headline was the fire cover on every project while the row that
    // sets the condition wrote a key only the stair path read.
    durabilityCoverMm:
        projectDurabilityCondition(p)?.coverMm(
          prestressed:
              a.text('cover', 'prestressed', 'no') == 'yes' ||
              a.text('cover', 'prestressed', 'no') == 'true',
        ) ??
        a.number('cover', 'durability', 0),
    // The environment is the project's, and tables (2-21) to (2-23) give the
    // cover from it. Null is "not stated", and the field prints that rather
    // than a zero that reads as nothing asked.
    durabilityCondition: projectDurabilityCondition(p),
    // The card writes `yes`/`no`; older projects hold `true`/`false`. Both are
    // read, because a prestressed member read as reinforced takes the
    // reinforced column of every table it answers to.
    prestressed:
        a.text('cover', 'prestressed', 'no') == 'yes' ||
        a.text('cover', 'prestressed', 'no') == 'true',
    // Null when the project holds none: the 20 that stood here was the
    // aggregate card's starting value, and a spacing checked against it is a
    // check about another building.
    aggregateSizeMm: a.maybeNumber('cover', 'aggregateSize'),
    aggregate: AggregateType.values.firstWhere(
      (t) => t.name == aggregateName,
      orElse: () => AggregateType.carbonate,
    ),
    beamContinuous: true,
  );
  bool enteredIn(String key) {
    if (!i.supplied || p == null) return true; // the demo building: the app's own
    final num? v = p.value<num>('cover', key);
    return v != null && v > 0;
  }

  return CoverReadiness(
    covers: covers,
    unset: unset,
    demo: p == null && i.supplied,
    columnCoverEntered: enteredIn('column'),
    beamCoverEntered: enteredIn('beam'),
  );
}

/// The four cover keys, written once for a project that has chosen an exposure
/// section.
///
/// The engine reads the column's cover from `cover/column` ([coverReadiness]
/// and [enteredIn]), and the app writes it in two places: the new-project path
/// and the cover card on the inputs page. A project that reached the design
/// without passing either - a file made before the field existed, a test
/// fixture, a project whose section was chosen on a screen that did not write
/// the four - has the key **absent**, not zero, and every column and footing
/// design is refused with a sentence that names a field nobody was sent to.
///
/// This is that one place: given a project whose exposure section is chosen,
/// the four covers it does not hold are written from جدول (٤-١٣) - the code's
/// number for the section the engineer chose, not a default the app picked -
/// and a number he typed is never overwritten. A project with no exposure
/// section gets nothing: the table has no entry without one, and the refusal
/// says so rather than the app choosing 25 mm.
bool ensureProjectCover(Project p) {
  if (projectExposureSection(p) == null) return false;
  final CoverInputs covers = coverReadiness(ProjectInputs(project: p)).covers;
  bool wrote = false;
  for (final (String member, double mm) in <(String, double)>[
    ('column', covers.columnMm),
    ('beam', covers.beamMm),
    ('slab', covers.slabMm),
    ('footing', covers.footingMm),
  ]) {
    final num? held = p.value<num>('cover', member);
    if (held != null && held > 0) continue;
    p.setValue('cover', member, mm);
    wrote = true;
  }
  return wrote;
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
  // A grade of zero is a grade that was not entered, and it is handed back as
  // absent rather than as the number zero. The list below already said so; the
  // value did not, so every caller that tested `fcu == null` read a zero as a
  // grade and divided by it - a beam depth of `Infinity`, and a page that threw
  // while it was being built. One reading of "not entered", or the readers
  // disagree with the list.
  final bool hasFcu = fcu != null && fcu > 0;
  final bool hasFy = fy != null && fy > 0;
  return MaterialsReadiness(
    fcu: hasFcu ? fcu : null,
    fy: hasFy ? fy : null,
    barDiaMm: barDia != null && barDia > 0 ? barDia : null,
    unset: [
      if (!hasFcu) 'f_cu',
      if (!hasFy) 'f_y',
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

