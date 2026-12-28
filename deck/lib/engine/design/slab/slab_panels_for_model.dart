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

/// One panel's design, with the place it came from.
class SlabPanel {
  const SlabPanel({
    required this.id,
    required this.i,
    required this.j,
    required this.shortSpanM,
    required this.longSpanM,
    required this.design,
  });

  /// 'S1' and so on: the model's own panel id, which the drawing and the
  /// schedule both use.
  final String id;
  final int i, j;
  final double shortSpanM, longSpanM;
  final TwoWayDesign design;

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
  });

  final List<SlabPanel> panels;

  /// The inputs the design needs and the model does not hold, in words. Empty
  /// when every panel was designed.
  final List<String> missing;

  /// The panels the engine refused, with the reason it gave.
  final List<String> refused;

  bool get complete => missing.isEmpty && refused.isEmpty;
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

  final grades = materialsReadiness(model.inputs);
  final fcu = grades.fcu;
  final fy = grades.fy;
  if (fcu == null) missing.add('the concrete grade f_cu');
  if (fy == null) missing.add('the steel grade f_y');

  // The slab's own cover, from the cover module the cover card writes. Not the
  // placeholder the reader hands back when it is unset: a slab designed on the
  // wrong cover is a slab designed on the wrong depth.
  final cover = model.inputs.project?.value<num>('cover', 'slab')?.toDouble();
  if (cover == null || cover <= 0) {
    missing.add('the slab cover');
  }

  final loads = model.loads;
  final dead = loads.totalDeadKnm2;
  final live = loads.liveKnm2;
  final wu = loads.factoredKnm2;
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
  // The thickness the building holds, not the engine's minimum. The override
  // existed and nobody passed it, so a project that entered 180 mm was designed
  // at the 120 mm the span asks for - and بند ٩'s top mesh, which starts above
  // 160 mm, never applied to a slab the engineer had made thick enough for it.
  final double? thickness =
      thicknessOverrideMm ??
      (model.slabThicknessM > 0 ? model.slabThicknessM * 1000 : null);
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
        thicknessOverrideMm: thickness,
        // The span this panel runs into across its support, in the direction
        // the main steel runs: the next bay in that direction when there is
        // one, and null at the edge of the building. بند ٣'s first condition is
        // a comparison between the two spans, so an edge panel is not computed
        // rather than refused on a sentence.
        adjacentSpanMm: adjacentSpanMm(
          spans: xIsShort ? model.xSpans : model.ySpans,
          index: xIsShort ? i : j,
        ),
        monolithic: model.inputs.project?.value<String>('slab', 'monolithic') == 'true',
      );
      final id = 'S${panels.length + 1}';
      if (design == null) {
        // The engine refused the panel; the reason it can name is the reason
        // that is printed. A general sentence here hid the one refusal a man can
        // act on - the live load past table 6-1's own limit.
        refused.add(
          '$id (${(xs[i]).toStringAsFixed(1)},${(ys[j]).toStringAsFixed(1)}): '
          '${tableScopeRefusal(wLiveKnm2: live!) ?? 'the engine refused the panel'}',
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
          design: design,
        ),
      );
    }
  }
  return SlabPanels(
    panels: List<SlabPanel>.unmodifiable(panels),
    missing: const <String>[],
    refused: List<String>.unmodifiable(refused),
  );
}

/// The cover the slab design reads, for a caller that wants to print it.
double? slabCoverMm(ProjectInputs inputs) =>
    inputs.project?.value<num>('cover', 'slab')?.toDouble();

/// The bars a slab may be reinforced with, so a screen can say what the design
/// chose from.
List<double> get slabBarDiameters => kSlabBars;

/// The span a panel runs into, in metres, or null when it has no neighbour.
///
/// A panel at the edge of the building has nothing on the far side of that
/// support, and a building with one bay in the direction has nothing either.
/// Null is the honest answer and the curtailment row says so; it is not a zero
/// and it is not the panel's own span repeated, which would make every edge
/// panel "within tolerance" of itself.
double? adjacentSpanMm({
  required List<double> spans,
  required int index,
}) {
  if (spans.length < 2) return null;
  final int neighbour = index + 1 < spans.length ? index + 1 : index - 1;
  if (neighbour < 0) return null;
  final double span = spans[neighbour];
  return span > 0 ? span * 1000 : null;
}
