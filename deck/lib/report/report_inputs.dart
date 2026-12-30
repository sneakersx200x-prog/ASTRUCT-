import '../engine/design/slab/slab_engine.dart';
import '../engine/design/slab/slab_project_inputs.dart';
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
    // One reader, in the engine, so the report and the verification tab cannot
    // answer the same question two ways. This file used to hold the only copy.
    final SlabProjectRead read = slabFromProject(project, model: model);
    return _SlabRead(inputs: read.inputs, panel: read.panel, why: read.why);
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
