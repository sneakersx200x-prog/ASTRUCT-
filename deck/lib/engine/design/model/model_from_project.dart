// The building the 3D reads, from the project the man has open.
//
// AppState.model builds the spans, the floors, the storey heights and the three
// sizes - and stops there. It passes no walls and no footings, because the
// screens that design slabs and beams never needed them. A 3D opened on that
// model draws a frame standing in nothing: the columns and the beams are there,
// the walls he drew are not, and the picture looks finished anyway. This is the
// same model with the walls he drew on the plan, and the pads when the project
// carries them.
//
// Nothing here invents a member: a wall row that does not say where it stands is
// not drawn (plan_source already refuses it), and a footing with no column is
// left to the footings module to name.

import '../../input/project/project.dart';
import '../../../plan_editor/plan_source.dart';
import 'building_model.dart';
import '../../../engine/input/project/storage_keys.dart';

/// The open project as the 3D needs it, or null when it holds no geometry.
///
/// The same refusal as [AppState.model]: a building made of the app's own
/// defaults is a building nobody entered, and every number drawn from it would
/// be a number about someone else's building.
BuildingModel? modelFor3D(
  Project? p, {
  List<FootingNode> footings = const <FootingNode>[],
}) {
  if (p == null) return null;
  final List<double> xSpans = p.numbersAt(StorageKey.modelXSpans, const <double>[]);
  final List<double> ySpans = p.numbersAt(StorageKey.modelYSpans, const <double>[]);
  final List<double> heights =
      p.numbersAt(StorageKey.modelStoreyHeights, const <double>[]);
  final double? floors = p.numberAt(StorageKey.modelFloors);
  final double? columnSide = p.numberAt(StorageKey.modelColumnSideM);
  final double? beamWidth = p.numberAt(StorageKey.modelBeamWidthM);
  final double? slabThickness = p.numberAt(StorageKey.modelSlabThicknessM);
  if (xSpans.isEmpty ||
      ySpans.isEmpty ||
      heights.isEmpty ||
      floors == null ||
      columnSide == null ||
      beamWidth == null ||
      slabThickness == null) {
    return null;
  }

  final int storeys = floors.round();
  return BuildingModel(
    xSpans: xSpans,
    ySpans: ySpans,
    floors: storeys < 1 ? 1 : storeys,
    storeyHeightM: heights.first,
    storeyHeights: heights,
    columnSideM: columnSide,
    beamWidthM: beamWidth,
    slabThicknessM: slabThickness,
    walls: wallsOf(planSourceOf(p)),
    footings: footings.isEmpty ? null : footings,
  );
}

/// The walls the plan holds, as the model carries them.
///
/// A wall row that is on the drawing is a wall in the building: the same row the
/// walls screen prints and the 3D builds. A row with no length is not a wall,
/// and it is dropped here for the same reason the drawing drops it.
List<WallNode>? wallsOf(PlanSource src) {
  final List<WallNode> out = <WallNode>[];
  for (final PlanWall w in src.walls) {
    // No dart:ui here: the engine is pure Dart, and a wall's length is
    // arithmetic on the two points, not a geometry type from the framework.
    final double dx = w.b.dx - w.a.dx;
    final double dy = w.b.dy - w.a.dy;
    if (dx * dx + dy * dy < 1e-18) continue;
    out.add(
      WallNode(
        id: w.id,
        x0: w.a.dx,
        y0: w.a.dy,
        x1: w.b.dx,
        y1: w.b.dy,
        thicknessM: w.thicknessM,
        heightM: w.heightM,
        level: w.level,
      ),
    );
  }
  return out.isEmpty ? null : out;
}
