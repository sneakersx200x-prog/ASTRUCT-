import '../engine/design/slab/slab_engine.dart';
import '../engine/design/slab/slab_waiver_declarations.dart';
import '../engine/design/model/building_model.dart';
import '../engine/input/project/project.dart';
import 'doc_l10n.dart';

/// What a project holds, read into the engines' own inputs.
///
/// The report is built from the project and from nothing else. Not from a
/// screen's controllers, which hold what that screen happened to have in memory
/// when the button was pressed: two sources for what a report contains drift the
/// first time a screen changes, and the drift is invisible. One source, and a
/// gap in it is named.
///
/// A module the project cannot supply is not guessed at and not dropped. It
/// comes back in [absent] with the keys that are missing, and the set's index
/// prints that line where the member would have been: a cover that leaves a
/// module out reads as a set that has no such module.
class ReportInputs {
  const ReportInputs({
    this.slab,
    this.panel,
    this.absent = const <String, String>{},
  });

  /// The slab's five entered numbers, or null when the project has none.
  final SlabInputs? slab;

  /// The panel those numbers design, or null when the project does not say
  /// which panel it is.
  final PanelResult? panel;

  /// Module name to the reason it could not be read, in the sheet's words.
  final Map<String, String> absent;

  /// The module the slab screen writes under, and the keys it writes.
  ///
  /// The keys are the screen's own, character for character: it writes `barDia`
  /// and not `barDiameter`, and a reader that asks for the name it prefers
  /// reports the bar as missing on every project the engineer filled in. The
  /// engine's own reader (`slab_project_inputs.dart`) reads the same nine.
  ///
  /// The five numbers are the screen's own fields. The span, the other span,
  /// the load and the continuity are what the engine needs to design a panel,
  /// and they are not among them yet: the screen reads them from its own
  /// controllers and keeps them there, so a project opened tomorrow cannot
  /// rebuild the panel it printed today.
  static const String slabModule = 'slab';

  /// The cover's own module and key.
  ///
  /// It is not the slab's: the cover rule and this design both read it, so the
  /// slab screen writes it under `cover/slab` - `SlabField('cover', ..., module:
  /// 'cover', storeKey: 'slab')` - and this reader asked for `slab/cover`, a key
  /// no screen in this app writes. A project the engineer filled in therefore
  /// reached the set as "the slab is missing: cover", and the sheet that did
  /// print was printed from a number typed into a fixture.
  static const String coverModule = 'cover';
  static const String coverKey = 'slab';

  static const List<String> slabFieldKeys = <String>[
    'fcu',
    'fy',
    'barDia',
    'thickness',
  ];
  static const List<String> slabPanelKeys = <String>[
    'spanM',
    'otherSpanM',
    'wu',
  ];

  /// The panel's end continuity, under either of the two names it is kept by.
  ///
  /// The slab page writes one number per direction - `shortContinuity` and
  /// `longContinuity` - because a two-way panel can be continuous one way and
  /// not the other. This reader asked for `continuity`, which no screen writes:
  /// the panel was never found, and the report set said "not in the set" for
  /// every project no matter what the engineer entered. The one-way panel this
  /// reader designs turns on the short direction's number.
  static double? panelContinuity(Project project) =>
      project.maybeNumber(slabModule, 'continuity') ??
      project.maybeNumber(slabModule, 'shortContinuity');

  /// [model], when the caller has it, is where the panel's design load comes
  /// from. The slab's own `wu` key was a copy of the building's load written by
  /// a screen, and a copy is a second source: the report reads the load the
  /// building carries, and falls back to the stored key only for a project with
  /// no model to ask.
  static ReportInputs of(Project project, {BuildingModel? model, String lang = 'en'}) {
    final _SlabRead slab = _slabFromProject(project, model: model, lang: lang);
    return ReportInputs(
      slab: slab.inputs,
      panel: slab.panel,
      absent: <String, String>{if (slab.why != null) 'slab': slab.why!},
    );
  }

  /// The slab, read in one place.
  ///
  /// This is the only code in the report that knows the slab's keys, and it is
  /// where `slabFromProject(project)` from
  /// `lib/engine/design/slab/slab_project_inputs.dart` goes the day it lands:
  /// the engine owns the reading of its own inputs and the refusals that go
  /// with it - a cleared field is absent and not zero, a continuity that is not
  /// 0/1/2 is refused, a span the project does not hold is named and not
  /// invented - and the report must not be a second reader of the same keys
  /// with a second set of refusals. When that function exists this body becomes
  /// `return _SlabRead.from(slabFromProject(project));` and nothing else here
  /// changes.
  static _SlabRead _slabFromProject(Project project,
      {BuildingModel? model, String lang = 'en'}) {
    // The five the section is made of, then the four the panel is designed
    // from. They are two steps and not one: a project with a section and no
    // span has a slab the sheet can name and a panel nobody can design, and
    // saying "the slab is missing" over five numbers the engineer entered is
    // the same mistake as printing a span he never wrote.
    final List<String> noSection = <String>[
      for (final String k in slabFieldKeys)
        if (project.maybeNumber(slabModule, k) == null) k,
      if (project.maybeNumber(coverModule, coverKey) == null) 'cover',
    ];
    if (noSection.isNotEmpty) {
      return _SlabRead(why: _notSaved(project, noSection));
    }
    final SlabInputs inputs = SlabInputs(
      fcu: project.maybeNumber(slabModule, 'fcu')!,
      fy: project.maybeNumber(slabModule, 'fy')!,
      cover: project.maybeNumber(coverModule, coverKey)!,
      barDiameter: project.maybeNumber(slabModule, 'barDia')!,
      thickness: project.maybeNumber(slabModule, 'thickness')!,
    );
    // The panel's two spans are the building's, like its load: the screen's
    // field is a copy typed on one page, and a copy that nobody refreshes is a
    // span from another day. The stored key answers only when there is no
    // model to ask - a project read without one, which is how a file is opened
    // before its building is.
    final double? spanM =
        model?.xSpans.isNotEmpty == true
        ? model!.xSpans.first
        : project.maybeNumber(slabModule, 'spanM');
    final double? otherSpanM =
        model?.ySpans.isNotEmpty == true
        ? model!.ySpans.first
        : project.maybeNumber(slabModule, 'otherSpanM');
    if (spanM == null || otherSpanM == null) {
      return _SlabRead(inputs: inputs, why: 'span');
    }
    final double? read = panelContinuity(project);
    if (read == null) {
      return _SlabRead(
        inputs: inputs,
        why: 'continuity',
      );
    }
    final double continuity = read;
    // A continuity that is not 0, 1 or 2 is refused, not rounded into one of
    // them: the end condition decides the moment, and a guessed one is a
    // different panel printed under this one's name.
    if (continuity != continuity.roundToDouble() ||
        !<double>[0, 1, 2].contains(continuity)) {
      return _SlabRead(
        inputs: inputs,
        why: 'continuity',
      );
    }
    // The live load the deflection waiver is checked against, from the loads
    // module: the same `live` number every other element reads. It used to be a
    // 2.0 default inside deflectionWaiver, so a slab carrying 6 kN/m2 took the
    // table's exemption while the page says the table stops at 5.
    final double? liveKnm2 = project.maybeNumber('loads', 'live');
    // The design load: the building's own, when the caller has the model. The
    // stored key is a copy some screen wrote, and a copy that nobody refreshes
    // is a number from another day.
    final double? wu =
        model?.loads.factoredKnm2 ?? project.maybeNumber(slabModule, 'wu');
    if (wu == null) {
      return _SlabRead(inputs: inputs, why: 'load');
    }
    final ({bool? ordinaryUse, bool? finishesTolerate}) waiverDeclarations =
        slabWaiverDeclarationsOf(project);
    final PanelResult panel = designOneWayPanel(
      spanM: spanM,
      otherSpanM: otherSpanM,
      wu: wu,
      fcu: inputs.fcu,
      fy: inputs.fy,
      thickness: inputs.thickness,
      cover: inputs.cover,
      barDiameter: inputs.barDiameter,
      continuity: continuity.round(),
      liveKnm2: liveKnm2,
      // A solid rectangular slab: the table's own row and the rectangular case
      // of para (هـ). Stated, not defaulted.
      waiverRow: DeflectionTableRow.solid,
      teeFactor: 1.0,
      // cl 4-3-2's two declarations, from the project: absent is nobody
      // having said, and then the exemption is not granted.
      ordinaryUse: waiverDeclarations.ordinaryUse,
      finishesTolerate: waiverDeclarations.finishesTolerate,
    );
    return _SlabRead(inputs: inputs, panel: panel);
  }

  /// Why a module cannot be read, in the words of the keys it is missing.
  ///
  /// Nothing is said about a module the engineer has not touched: a project
  /// with no slab is a project with no report, and an index of modules nobody
  /// filled in reads as a set that lost them.
  /// A reason is a code, not a sentence: `continuity`, `load`.
  ///
  /// This file reads a project; it does not write a sheet. A sentence written
  /// here prints in one language whatever the sheet's language is, and the
  /// cover cannot translate a sentence it did not write. The cover turns the
  /// code into the sheet's words (docGap), so the Arabic lives with the rest of
  /// the Arabic and this file holds none.
  ///
  /// Why the member is not computed, in words the sheet may print.
  ///
  /// Null for a module the engineer has not touched: nothing is said about a
  /// module nobody filled in, and the index does not name it.
  ///
  /// Empty for a module he did fill in and this reader could not read. The
  /// index names it as not computed and prints nothing else. It used to print
  /// the keys the screen never saved - "the slab screen does not save spanM,
  /// ..." - which is a note about the app's own defect on a sheet an engineer
  /// hands over. The defect is the screen's to fix; the sheet is not where it
  /// is reported.
  static String? _notSaved(Project project, List<String> keys) =>
      (project.modules[slabModule]?.isNotEmpty ?? false) ? '' : null;
}

/// What the slab reader found: the inputs and the panel they design, or why it
/// could not read them.
class _SlabRead {
  const _SlabRead({this.inputs, this.panel, this.why});
  final SlabInputs? inputs;
  final PanelResult? panel;
  final String? why;
}
