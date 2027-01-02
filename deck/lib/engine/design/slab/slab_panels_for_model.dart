// The slabs of a building, designed panel by panel, so the bill can count their
// steel and their concrete.
//
// The slab engine designs one panel and the slab schedule counts its bars; what
// was missing is the step between the model and those two. Without it the bill
// had no slab steel at all and said so - the largest single gap in the
// reinforcement, 8,649 kg against the sheet.
//
// Every input comes from the model: the panel's two spans from the grid, its
// continuity from whether each edge is shared with another panel, the loads
// from the model's one load model, the grades from the project, and the cover
// from the cover module. What is not in the model is named in [missing] rather
// than defaulted: a slab designed on a stand-in cover is a slab nobody checked.
import '../../input/project/project_inputs.dart';
import '../model/building_model.dart';
import 'slab_two_way.dart';
import '../../input/covers/cover_table.dart'
    show CoverColumn, designCoverOrNull;
import '../../input/covers/durability_table.dart'
    show projectDurabilityCondition;
import '../../input/project/crack_section.dart';

/// One panel's design, with the place it came from.
class SlabPanel {
  const SlabPanel({
    required this.id,
    required this.i,
    required this.j,
    required this.shortSpanM,
    required this.longSpanM,
    required this.design,
    required this.xIsShort,
  });

  /// 'S1' and so on: the model's own panel id, which the drawing and the
  /// schedule both use.
  final String id;
  final int i, j;
  final double shortSpanM, longSpanM;
  final TwoWayDesign design;

  /// Whether the short span runs along x. The direction of the main steel, and
  /// so the direction a bottom bar is curtailed in: item 3 of 6-2-1-2-3 compares
  /// two spans that are adjacent in that direction, and a caller cannot tell
  /// which neighbour that is without this.
  final bool xIsShort;

  /// The id and design in the shape the schedule takes.
  ({String id, TwoWayDesign design}) get forSchedule =>
      (id: id, design: design);
}

/// The panels of a building, and what stopped the ones that are absent.
class SlabPanels {
  const SlabPanels({
    required this.panels,
    required this.missing,
    required this.refused,
    this.refusedPanels = const <({String id, String key, List<String> args})>[],
  });

  final List<SlabPanel> panels;

  /// The inputs the design needs and the model does not hold, in words. Empty
  /// when every panel was designed.
  final List<String> missing;

  /// The panels the engine refused, with the reason it gave.
  final List<String> refused;

  /// The same refusals as a key and the numbers it asks for, so a sheet prints
  /// the engine's own sentence in the reader's language instead of composing
  /// one from a code. A refused panel that vanishes from the sheet is worse
  /// than a wrong number: the sheet then looks complete.
  final List<({String id, String key, List<String> args})> refusedPanels;

  bool get complete => missing.isEmpty && refused.isEmpty;
}

/// The span of the panel beside [panel] **along the direction of the cut**, mm,
/// or null when there is no panel there.
///
/// Item 3 of 6-2-1-2-3 compares two spans that are ADJACENT, and the two spans
/// that meet at a shared edge are the two spans along that edge's axis - not a
/// panel's short span and its own long span, which are two directions of one bay
/// and are not adjacent to each other. The neighbour is found on the grid the
/// panels carry, and the number returned is its span along the same axis.
///
/// Null is an edge bay: nothing to compare, which is a different answer from a
/// difference of zero per cent.
double? adjacentSpanAlongCutMm(List<SlabPanel> panels, SlabPanel panel) {
  for (final SlabPanel other in panels) {
    if (identical(other, panel)) continue;
    final bool neighbour = panel.xIsShort
        ? (other.j == panel.j && (other.i - panel.i).abs() == 1)
        : (other.i == panel.i && (other.j - panel.j).abs() == 1);
    if (neighbour) {
      return (other.xIsShort ? other.shortSpanM : other.longSpanM) * 1000;
    }
  }
  return null;
}

/// Designs every panel of [model] that the engine will design.
///
/// [barMm] is the bar the effective depth is taken with before the schedule
/// chooses one; it is the smallest bar the schedule carries, so the depth is
/// the conservative one.
SlabPanels slabPanelsForModel(
  BuildingModel model, {
  double? barMm,
  double? thicknessOverrideMm,
}) {
  final missing = <String>[];
  final refused = <String>[];
  final refusedPanels = <({String id, String key, List<String> args})>[];

  // A ribbed or a waffle panel is not a solid slab, and this engine has no
  // business printing a solid section for one: the weight would be the same and
  // the resistance, the steel and the ribs would all be of a different section.
  // The project's own type decides, and the refusal names it. The ribbed module
  // designs the panel from the dimensions of 6-2-2 p.6-14, and that design is
  // what the page, the schedule and the bill read.
  final int slabKind =
      (model.inputs.project?.maybeNumber('slab', 'type') ?? 0).round();
  if (slabKind != 0) {
    final String name = slabKind == 2 ? 'waffle' : 'ribbed (hordi)';
    return SlabPanels(
      panels: const <SlabPanel>[],
      missing: const <String>[],
      refused: <String>[
        'the slabs are $name, slab.type = $slabKind: the solid-slab engine does '
            'not design them and prints no section for them. The ribbed module '
            'designs them from the dimensions of 6-2-2 p.6-14, and that is the '
            'design the page, the schedule and the bill read.',
      ],
    );
  }

  final grades = model.grades;
  final fcu = grades.fcu;
  final fy = grades.fy;
  if (fcu == null) missing.add('the concrete grade f_cu');
  if (fy == null) missing.add('the steel grade f_y');

  // The slab's own cover, read through the same door the design reads it by:
  // the typed number raised to جدول (٤-١٣) for the project's exposure section.
  // The raw typed number was read here and the table at the design, so a
  // section-3 building was told its cover was fine and then designed on 20 mm.
  final double? cover = slabCoverMm(model.inputs);
  if (cover == null || cover <= 0) {
    missing.add(
      model.inputs.project?.value<num>('cover', 'slab') == null
          ? 'the slab cover'
          : 'the exposure section (the slab cover is read from Table 4-13 '
              'through it, and the app does not choose one)',
    );
  }

  // The sustained part of the live load, from the project's own field. The
  // print names the quantity and gives it no value (p.4-64), so an absent key
  // is not a zero: without it Eq 4-80's after-finishes part is not computed and
  // the deflection row says so.
  final double? sustainedLiveFraction =
      model.inputs.project?.maybeNumber('slab', 'sustainedLiveFraction');

  // The two duration factors of Eq 4-73, from the project. The print gives the
  // factors per age and leaves the age to the designer, so they are entered,
  // not assumed: the app used to take five years and three months for every
  // slab, and with that pair the after-finishes part comes out equal to the
  // whole instantaneous deflection whatever the sustained share is.
  final double? zeta1 = model.inputs.project?.maybeNumber('slab', 'zeta1');
  final double? zeta2 = model.inputs.project?.maybeNumber('slab', 'zeta2');

  final loads = model.loads;
  final dead = loads.totalDeadKnm2;
  final live = loads.liveKnm2;
  final wu = model.designLoadKnm2;
  if (dead == null) missing.add('the dead load (finishes, plaster, partitions, extra)');
  if (live == null) missing.add('the live load');
  if (wu == null) missing.add('the design load');

  if (missing.isNotEmpty) {
    return SlabPanels(
      panels: const <SlabPanel>[],
      missing: missing,
      refused: const <String>[],
    );
  }

  final bar = barMm ?? kSlabBars.first;
  // The thickness the man entered is the slab's thickness, not a suggestion.
  // The engine used to design its own (the deflection route's 125 mm rounded
  // to 130) while the concrete, the schedule and the bill all read the model's
  // 140: one slab with two thicknesses, and the steel was the one that lost.
  // The entered number governs from here, and the clause's requirement is
  // still computed and printed beside it - a slab thinner than the route asks
  // for is designed at the requirement and says so, never quietly thinner.
  final double? enteredMm =
      thicknessOverrideMm ?? model.slabThicknessM * 1000;
  final panels = <SlabPanel>[];
  final xs = model.xLines, ys = model.yLines;
  final nx = model.xSpans.length, ny = model.ySpans.length;
  for (var i = 0; i < nx; i++) {
    for (var j = 0; j < ny; j++) {
      final xSpan = model.xSpans[i];
      final ySpan = model.ySpans[j];
      // An edge is continuous when another panel stands on the far side of it.
      final xContinuous = (i > 0 ? 1 : 0) + (i < nx - 1 ? 1 : 0);
      final yContinuous = (j > 0 ? 1 : 0) + (j < ny - 1 ? 1 : 0);
      final xIsShort = xSpan <= ySpan;
      final shortSpan = xIsShort ? xSpan : ySpan;
      final longSpan = xIsShort ? ySpan : xSpan;
      final design = designTwoWaySolid(
        shortSpan: shortSpan,
        longSpan: longSpan,
        wuKnm2: wu!,
        wDeadKnm2: dead!,
        wLiveKnm2: live!,
        fcu: fcu!,
        fy: fy!,
        coverMm: cover!,
        barMm: bar,
        shortContinuity: xIsShort ? xContinuous : yContinuous,
        longContinuity: xIsShort ? yContinuous : xContinuous,
        // The clause's own thickness first: the entered value is applied
        // below only when it is the thicker of the two.
        thicknessOverrideMm: null,
        sustainedLiveFraction: sustainedLiveFraction,
        zeta1: zeta1,
        zeta2: zeta2,
      );
      final id = 'S${panels.length + 1}';
      // The entered thickness, when it is thicker than the clause's: the
      // panel is designed at the slab the man is actually pouring. A design
      // below the clause's requirement is not made here - the requirement wins
      // and the card prints both numbers.
      final TwoWayDesign? atEntered = design == null ||
              enteredMm == null ||
              enteredMm <= design.thickness
          ? design
          : designTwoWaySolid(
              shortSpan: shortSpan,
              longSpan: longSpan,
              wuKnm2: wu!,
              wDeadKnm2: dead!,
              wLiveKnm2: live!,
              fcu: fcu!,
              fy: fy!,
              coverMm: cover!,
              barMm: bar,
              shortContinuity: xIsShort ? xContinuous : yContinuous,
              longContinuity: xIsShort ? yContinuous : xContinuous,
              thicknessOverrideMm: enteredMm,
              sustainedLiveFraction: sustainedLiveFraction,
              zeta1: zeta1,
              zeta2: zeta2,
            );
      if (atEntered == null) {
        // Which of the four the engine needs is missing, named rather than
        // guessed: the design is refused only when a span or a grade is not
        // above zero.
        final List<String> unset = <String>[
          if ((shortSpan ?? 0) <= 0) 'the short span',
          if ((longSpan ?? 0) <= 0) 'the long span',
          if ((fcu ?? 0) <= 0) 'f_cu',
          if ((fy ?? 0) <= 0) 'f_y',
        ];
        refusedPanels.add((
          id: id,
          key: 'the panel is not designed: {0} is not entered',
          args: <String>[unset.isEmpty ? 'an input' : unset.join(', ')],
        ));
        refused.add(
          '$id (${(xs[i]).toStringAsFixed(1)},${(ys[j]).toStringAsFixed(1)}): '
          'the engine refused the panel',
        );
        continue;
      }
      panels.add(
        SlabPanel(
          id: id,
          i: i,
          j: j,
          shortSpanM: shortSpan,
          longSpanM: longSpan,
          design: atEntered,
          xIsShort: xIsShort,
        ),
      );
    }
  }
  return SlabPanels(
    panels: List<SlabPanel>.unmodifiable(panels),
    missing: const <String>[],
    refused: List<String>.unmodifiable(refused),
    refusedPanels: List<({String id, String key, List<String> args})>.unmodifiable(
      refusedPanels,
    ),
  );
}

/// The cover the slab design reads, for a caller that wants to print it: the
/// typed number raised to جدول (٤-١٣) ص.٤-٧٢ in the walls-and-solid-slabs
/// column, which is the column a solid slab reads. Same function the slab's own
/// reader uses, so the printed number and the designed number cannot differ.
double? slabCoverMm(ProjectInputs inputs) {
  final double? typed =
      inputs.project?.value<num>('cover', 'slab')?.toDouble();
  if (typed == null) return null;
  return designCoverOrNull(
    typedMm: typed,
    section: projectExposureSection(inputs.project),
    column: CoverColumn.wallsAndSolidSlabs,
    fcu: inputs.project?.value<num>('slab', 'fcu')?.toDouble() ?? 0,
    largestBarMm: inputs.project?.value<num>('slab', 'barDia')?.toDouble() ?? 0,
    fireMm: designFireMm(inputs, 'slab'),
    durabilityMm: projectDurabilityCondition(inputs.project)?.coverMm(
      prestressed:
          inputs.project?.value<String>('cover', 'prestressed') == 'yes' ||
          inputs.project?.value<String>('cover', 'prestressed') == 'true',
    ) ??
        0,
  )?.mm;
}

/// The bars a slab may be reinforced with, so a screen can say what the design
/// chose from.
List<double> get slabBarDiameters => kSlabBars;
