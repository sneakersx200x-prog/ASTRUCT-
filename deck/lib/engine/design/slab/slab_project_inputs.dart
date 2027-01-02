// The project's solid slab, read in one place.
//
// The report read it, and the verification tab had no solid slab at all: the
// tab's slabs are the two-way panels the model makes, and a project whose slab
// is a one-way solid slab was designed on its page, printed on its sheet, and
// never judged. Wiring the tab to the report's reader would have given the app
// two readers of the same keys with two sets of refusals, which is how two
// answers to one question start. This file is the one reader, and both call it.
//
// Nothing here invents a number. A key the project has not entered is named in
// [SlabProjectRead.why]; a continuity that is not 0, 1 or 2 is refused rather
// than rounded into one of them, because the end condition decides the moment.
import '../../input/covers/cover_table.dart'
    show CoverColumn, DesignCover, designCoverOrNull;
import '../../input/project/crack_section.dart' show projectExposureSection;
import '../../input/project/project.dart';
import '../layout/layout_engine.dart' show DeflectionTableRow;
import '../model/building_model.dart';
import 'slab_engine.dart';
import 'slab_waiver_declarations.dart';

/// The module the slab's own numbers live in.
const String kSlabProjectModule = 'slab';

/// The cover module and the key the slab's cover is kept under.
const String kSlabCoverModule = 'cover';
const String kSlabCoverKey = 'slab';

/// The five the section is made of. A project with these has a slab the sheet
/// can name, whether or not it can design one.
const List<String> kSlabSectionKeys = <String>['fcu', 'fy', 'barDia', 'thickness'];

/// The panel's end continuity, under either of the two names it is kept by.
///
/// The slab page writes one number per direction - `shortContinuity` and
/// `longContinuity` - because a two-way panel can be continuous one way and not
/// the other. The one-way panel this reader designs turns on the short
/// direction's number.
double? slabPanelContinuity(Project project) =>
    project.maybeNumber(kSlabProjectModule, 'continuity') ??
    project.maybeNumber(kSlabProjectModule, 'shortContinuity');

/// What the reader found: the inputs and the panel they design, or why not.
class SlabProjectRead {
  const SlabProjectRead({this.inputs, this.panel, this.why});

  /// The five numbers the section is made of, when the project holds them.
  final SlabInputs? inputs;

  /// The panel they design, when every input is there.
  final PanelResult? panel;

  /// Why the panel is not designed: `span`, `continuity`, `load`, or the
  /// project's own note about what it has not entered. Null when it designed.
  final String? why;

  bool get designed => panel != null;
}

/// The project's solid slab, designed once.
///
/// [model], when the caller has it, is where the panel's spans and its design
/// load come from: the screen's fields are copies typed on one page, and a copy
/// that nobody refreshes is a span from another day. The stored keys answer
/// only when there is no model to ask.
SlabProjectRead slabFromProject(Project project, {BuildingModel? model}) {
  final List<String> noSection = <String>[
    for (final String k in kSlabSectionKeys)
      if (project.maybeNumber(kSlabProjectModule, k) == null) k,
    if (project.maybeNumber(kSlabCoverModule, kSlabCoverKey) == null) 'cover',
  ];
  if (noSection.isNotEmpty) {
    return SlabProjectRead(why: _notSaved(project, noSection));
  }
  // The cover the sheet designs on: the typed number raised to جدول (٤-١٣) for
  // the project's exposure section. This read used to take the typed number
  // straight into the design, so the sheet designed the slab at 20 mm whatever
  // the section was, while the input layer beside it refused without one - two
  // readers of one number and two answers. The table is the one door, and a
  // project with no section is refused by name rather than designed.
  final double typedCover =
      project.maybeNumber(kSlabCoverModule, kSlabCoverKey)!;
  final DesignCover? slabCover = designCoverOrNull(
    typedMm: typedCover,
    section: projectExposureSection(project),
    column: CoverColumn.wallsAndSolidSlabs,
    fcu: project.maybeNumber(kSlabProjectModule, 'fcu')!,
    largestBarMm: project.maybeNumber(kSlabProjectModule, 'barDia')!,
  );
  if (slabCover == null) {
    return const SlabProjectRead(
      why: 'the exposure section (the slab\'s cover is read from Table 4-13 '
          'through it, and the app does not choose one)',
    );
  }
  final SlabInputs inputs = SlabInputs(
    fcu: project.maybeNumber(kSlabProjectModule, 'fcu')!,
    fy: project.maybeNumber(kSlabProjectModule, 'fy')!,
    cover: slabCover.mm,
    barDiameter: project.maybeNumber(kSlabProjectModule, 'barDia')!,
    thickness: project.maybeNumber(kSlabProjectModule, 'thickness')!,
  );
  final double? spanM = model?.xSpans.isNotEmpty == true
      ? model!.xSpans.first
      : project.maybeNumber(kSlabProjectModule, 'spanM');
  final double? otherSpanM = model?.ySpans.isNotEmpty == true
      ? model!.ySpans.first
      : project.maybeNumber(kSlabProjectModule, 'otherSpanM');
  if (spanM == null || otherSpanM == null) {
    return SlabProjectRead(inputs: inputs, why: 'span');
  }
  final double? read = slabPanelContinuity(project);
  if (read == null) {
    return SlabProjectRead(inputs: inputs, why: 'continuity');
  }
  if (read != read.roundToDouble() || !<double>[0, 1, 2].contains(read)) {
    return SlabProjectRead(inputs: inputs, why: 'continuity');
  }
  final double? liveKnm2 = project.maybeNumber('loads', 'live');
  final double? wu =
      model?.loads.factoredKnm2 ??
      project.maybeNumber(kSlabProjectModule, 'wu');
  if (wu == null) {
    return SlabProjectRead(inputs: inputs, why: 'load');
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
    continuity: read.round(),
    liveKnm2: liveKnm2,
    // A solid rectangular slab: the table's own row and the rectangular case
    // of para (هـ). Stated, not defaulted.
    waiverRow: DeflectionTableRow.solid,
    teeFactor: 1.0,
    // cl 4-3-2's two declarations, from the project: absent is nobody having
    // said, and then the exemption is not granted.
    ordinaryUse: waiverDeclarations.ordinaryUse,
    finishesTolerate: waiverDeclarations.finishesTolerate,
  );
  return SlabProjectRead(inputs: inputs, panel: panel);
}

/// Null for a module the engineer has not touched: nothing is said about a
/// module nobody filled in. Empty for a module he did fill in and this reader
/// could not read - the keys are not printed at the reader, they are the app's.
String? _notSaved(Project project, List<String> keys) =>
    (project.modules[kSlabProjectModule]?.isNotEmpty ?? false) ? '' : null;
