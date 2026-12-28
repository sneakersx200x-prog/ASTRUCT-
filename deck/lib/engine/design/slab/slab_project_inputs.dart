// The slab the project holds, read back as the numbers the engine designs on.
//
// The screen kept four of them in its own controllers: the span, the other
// span, the design load and the end continuity. The plate could be drawn while
// the screen was open and never again, because the project held the section's
// five numbers and not the four the panel is designed on. A report that cannot
// be rebuilt from the project it belongs to is not a report, so the four are
// project inputs now and this is the one place that reads them.
//
// A blank field is absent, not a zero: nothing here fills a gap with a stand-in
// span or a default load. What the project does not hold is named in [missing],
// and the panel is not designed at all until every number is there.
import '../../input/project/project.dart';
import 'slab_engine.dart';
import 'slab_top_mesh.dart';

/// The slab inputs the project holds, and what stopped the ones it does not.
class SlabProjectRead {
  const SlabProjectRead({
    this.inputs,
    this.panel,
    required this.missing,
  });

  /// The section's inputs - the five numbers and the top mesh - or null when
  /// one of the five is not in the project.
  final SlabInputs? inputs;

  /// The designed panel, or null when a number the panel needs is missing.
  final PanelResult? panel;

  /// Every input the design needs and the project does not hold, named in the
  /// screen's own words so a card can print them. Empty when the panel was
  /// designed.
  final List<String> missing;

  bool get complete => panel != null;
}

/// The slab the project holds, designed, or the gaps that stop it.
///
/// The keys are the slab module's, the same ones the screen writes: a screen
/// that saves a number under a key this reader does not know is a screen that
/// saved nothing.
SlabProjectRead slabFromProject(Project? p) {
  final List<String> missing = <String>[];

  final double? fcu = p?.maybeNumber('slab', 'fcu');
  final double? fy = p?.maybeNumber('slab', 'fy');
  final double? cover = p?.maybeNumber('slab', 'cover');
  final double? barDia = p?.maybeNumber('slab', 'barDia');
  final double? thickness = p?.maybeNumber('slab', 'thickness');
  final double? spanM = p?.maybeNumber('slab', 'spanM');
  final double? otherSpanM = p?.maybeNumber('slab', 'otherSpanM');
  final double? wu = p?.maybeNumber('slab', 'wu');
  final double? continuity = p?.maybeNumber('slab', 'continuity');

  if (fcu == null) missing.add('Concrete fcu');
  if (fy == null) missing.add('Steel fy');
  if (cover == null) missing.add('Clear cover');
  if (barDia == null) missing.add('Main bar db');
  if (thickness == null) missing.add('Thickness t');
  if (spanM == null) missing.add('Span L');
  if (otherSpanM == null) missing.add('Other span');
  if (wu == null) missing.add('Design load wu');
  // Continuity is not a length: 0, 1 or 2 and nothing else. A 5 typed there is
  // not a panel with five fixed ends, it is a number nobody can design on.
  final int? ends = continuity?.round();
  if (continuity == null) {
    missing.add('End continuity');
  } else if (ends != 0 && ends != 1 && ends != 2) {
    missing.add('End continuity (0, 1 or 2)');
  }

  final SlabInputs? inputs = missing.any(<String>[
    'Concrete fcu',
    'Steel fy',
    'Clear cover',
    'Main bar db',
    'Thickness t',
  ].contains)
      ? null
      : SlabInputs(
          fcu: fcu!,
          fy: fy!,
          cover: cover!,
          barDiameter: barDia!,
          thickness: thickness!,
          topMesh: SlabTopMeshLine(
            diameterMm: p?.maybeNumber('slab', 'topMeshDia'),
            spacingMm: p?.maybeNumber('slab', 'topMeshSpacing'),
          ),
        );

  if (missing.isNotEmpty) {
    return SlabProjectRead(inputs: inputs, missing: List<String>.unmodifiable(missing));
  }

  final PanelResult panel = designOneWayPanel(
    spanM: spanM!,
    otherSpanM: otherSpanM!,
    wu: wu!,
    fcu: fcu!,
    fy: fy!,
    thickness: thickness!,
    cover: cover!,
    barDiameter: barDia!,
    continuity: ends!,
  );
  return SlabProjectRead(
    inputs: inputs,
    panel: panel,
    missing: const <String>[],
  );
}
