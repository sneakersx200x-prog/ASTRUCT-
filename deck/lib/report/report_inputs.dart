import '../engine/design/slab/slab_engine.dart';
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
    'barDiameter',
    'thickness',
  ];
  static const List<String> slabPanelKeys = <String>[
    'spanM',
    'otherSpanM',
    'wu',
    'continuity',
  ];

  static ReportInputs of(Project project) {
    final Map<String, String> absent = <String, String>{};
    final List<String> missing = <String>[
      for (final String k in <String>[...slabFieldKeys, ...slabPanelKeys])
        if (project.maybeNumber(slabModule, k) == null) k,
    ];
    if (missing.isNotEmpty) {
      // Only a module the engineer has entered something into is named as
      // absent. A project with no slab at all is a project with no report, and
      // an index of modules nobody touched reads as a set that lost them.
      if (project.modules[slabModule]?.isNotEmpty ?? false) {
        absent['slab'] = 'the slab screen does not save ${missing.join(', ')}';
      }
      return ReportInputs(absent: absent);
    }
    final SlabInputs inputs = SlabInputs(
      fcu: project.maybeNumber(slabModule, 'fcu')!,
      fy: project.maybeNumber(slabModule, 'fy')!,
      cover: project.maybeNumber(slabModule, 'cover')!,
      barDiameter: project.maybeNumber(slabModule, 'barDiameter')!,
      thickness: project.maybeNumber(slabModule, 'thickness')!,
    );
    final PanelResult panel = designOneWayPanel(
      spanM: project.maybeNumber(slabModule, 'spanM')!,
      otherSpanM: project.maybeNumber(slabModule, 'otherSpanM')!,
      wu: project.maybeNumber(slabModule, 'wu')!,
      fcu: inputs.fcu,
      fy: inputs.fy,
      thickness: inputs.thickness,
      cover: inputs.cover,
      barDiameter: inputs.barDiameter,
      continuity: project.maybeNumber(slabModule, 'continuity')!.round(),
    );
    return ReportInputs(slab: inputs, panel: panel, absent: absent);
  }
}
