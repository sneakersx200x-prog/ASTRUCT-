import '../engine/design/seismic/seismic_engine.dart';
import '../engine/design/slab/slab_engine.dart';
import '../engine/input/project/seismic_project.dart';
import '../engine/input/project/project.dart';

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
    this.seismic,
    this.absent = const <String, String>{},
  });

  /// The slab's five entered numbers, or null when the project has none.
  final SlabInputs? slab;

  /// The panel those numbers design, or null when the project does not say
  /// which panel it is.
  final PanelResult? panel;

  /// The seismic run, when the project holds the input the engine ran on.
  ///
  /// The seismic module stores the input the card ran, encoded: the same input
  /// the card computed from, so the sheet prints the run the engineer saw and
  /// not a second one made from a guess.
  final SeismicReport? seismic;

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
  static const List<String> slabFieldKeys = <String>[
    'fcu',
    'fy',
    'cover',
    'barDia',
    'thickness',
  ];
  static const List<String> slabPanelKeys = <String>[
    'spanM',
    'otherSpanM',
    'wu',
    'continuity',
  ];

  static ReportInputs of(Project project) {
    final _SlabRead slab = _slabFromProject(project);
    final SeismicReport? seismic = _seismicFromProject(project);
    return ReportInputs(
      slab: slab.inputs,
      panel: slab.panel,
      seismic: seismic,
      absent: <String, String>{
        if (slab.why != null && slab.why!.isNotEmpty) 'slab': slab.why!,
        if (seismic == null && (project.modules[kSeismicModule]?.isNotEmpty ?? false))
          // sheet: deliberately English - a reason in the index for the
          // engineer, not a label on the drawing.
          kSeismicModule: 'the seismic screen has saved no input the engine ran',
      },
    );
  }

  /// The seismic run, from the input the card stored.
  ///
  /// The card encodes the input it ran under [kSeismicInputKey]; decoding it and
  /// running it again is the same run, not a second design. No input, no run:
  /// a seismic sheet made from defaults would print factors nobody computed.
  static SeismicReport? _seismicFromProject(Project project) {
    final Object? raw = project.modules[kSeismicModule]?[kSeismicInputKey];
    final SeismicInput? input = decodeSeismicInput(raw is String ? raw : null);
    if (input == null) return null;
    return SeismicRun.run(input);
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
  static _SlabRead _slabFromProject(Project project) {
    // The five the section is made of, then the four the panel is designed
    // from. They are two steps and not one: a project with a section and no
    // span has a slab the sheet can name and a panel nobody can design, and
    // saying "the slab is missing" over five numbers the engineer entered is
    // the same mistake as printing a span he never wrote.
    final List<String> noSection = <String>[
      for (final String k in slabFieldKeys)
        if (project.maybeNumber(slabModule, k) == null) k,
    ];
    if (noSection.isNotEmpty) {
      return _SlabRead(why: _notSaved(project, noSection));
    }
    final SlabInputs inputs = SlabInputs(
      fcu: project.maybeNumber(slabModule, 'fcu')!,
      fy: project.maybeNumber(slabModule, 'fy')!,
      cover: project.maybeNumber(slabModule, 'cover')!,
      barDiameter: project.maybeNumber(slabModule, 'barDia')!,
      thickness: project.maybeNumber(slabModule, 'thickness')!,
    );
    final List<String> noPanel = <String>[
      for (final String k in slabPanelKeys)
        if (project.maybeNumber(slabModule, k) == null) k,
    ];
    if (noPanel.isNotEmpty) {
      return _SlabRead(inputs: inputs, why: _notSaved(project, noPanel));
    }
    final double continuity = project.maybeNumber(slabModule, 'continuity')!;
    // A continuity that is not 0, 1 or 2 is refused, not rounded into one of
    // them: the end condition decides the moment, and a guessed one is a
    // different panel printed under this one's name.
    if (continuity != continuity.roundToDouble() ||
        !<double>[0, 1, 2].contains(continuity)) {
      return _SlabRead(
        inputs: inputs,
        why: 'End continuity (0, 1 or 2)',
      );
    }
    final PanelResult panel = designOneWayPanel(
      spanM: project.maybeNumber(slabModule, 'spanM')!,
      otherSpanM: project.maybeNumber(slabModule, 'otherSpanM')!,
      wu: project.maybeNumber(slabModule, 'wu')!,
      fcu: inputs.fcu,
      fy: inputs.fy,
      thickness: inputs.thickness,
      cover: inputs.cover,
      barDiameter: inputs.barDiameter,
      continuity: continuity.round(),
    );
    return _SlabRead(inputs: inputs, panel: panel);
  }

  /// Why a module cannot be read, in the words of the keys it is missing.
  ///
  /// Nothing is said about a module the engineer has not touched: a project
  /// with no slab is a project with no report, and an index of modules nobody
  /// filled in reads as a set that lost them.
  static String _notSaved(Project project, List<String> keys) =>
      (project.modules[slabModule]?.isNotEmpty ?? false)
          ? 'the slab screen does not save ${keys.join(', ')}'
          : '';
}

/// What the slab reader found: the inputs and the panel they design, or why it
/// could not read them.
class _SlabRead {
  const _SlabRead({this.inputs, this.panel, this.why});
  final SlabInputs? inputs;
  final PanelResult? panel;
  final String? why;
}
