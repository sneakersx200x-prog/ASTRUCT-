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
import 'loads_of_project.dart';
import '../../input/project/project_inputs.dart';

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
  final List<double> xSpans = p.numbers('model', 'xSpans', const <double>[]);
  final List<double> ySpans = p.numbers('model', 'ySpans', const <double>[]);
  final List<double> heights =
      p.numbers('model', 'storeyHeights', const <double>[]);
  final double? floors = p.maybeNumber('model', 'floors');
  final double? columnSide = p.maybeNumber('model', 'columnSideM');
  final double? beamWidth = p.maybeNumber('model', 'beamWidthM');
  final double? slabThickness = p.maybeNumber('model', 'slabThicknessM');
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
    // The project's loads and its own inputs, from the same reader the app's
    // model uses. A building built without them is a building whose beams have
    // no design load and whose members design on no grade: the walls page read
    // this builder and designed its columns on an empty frame.
    loads: loadsOfProject(p, slabThicknessM: slabThickness),
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: beamWidth * 1000,
      columnLeastDimensionMm: columnSide * 1000,
    ),
    // The roof's slope and the bay the plan marks for the stair: AppState.model
    // passes both, and this builder passed neither, so a 3D opened on a project
    // that states its slope drew a flat roof, and a project that marks a stair
    // bay opened with none. Null when the project holds neither - a roof nobody
    // stated is not a flat roof.
    roofTanSlope: p.maybeNumber('model', 'roofTanSlope'),
    stairI: p.maybeNumber('model', 'stairI')?.round(),
    stairJ: p.maybeNumber('model', 'stairJ')?.round(),
    walls: wallsWithTheirSeismicFlag(p, wallsOf(planSourceOf(p))),
    footings: footings.isEmpty ? null : footings,
  );
}

/// The plan's walls, each with the flag the project keeps for it.
///
/// A wall takes a share of the storey force only when the project says it is
/// part of the resisting system, and that answer lives on the wall's own loads
/// row (`modules['walls']['loads'][id]['seismic']`). A wall with no answer is
/// null - nobody having said is not a yes - and it is in the building without
/// being in the analysis.
List<WallNode>? wallsWithTheirSeismicFlag(Project p, List<WallNode>? walls) {
  if (walls == null) return null;
  final Object? raw = p.modules['walls']?['loads'];
  final Map<Object?, Object?> loads =
      raw is Map ? raw : const <Object?, Object?>{};
  return <WallNode>[
    for (final WallNode w in walls)
      switch (loads[w.id]) {
        final Map<Object?, Object?> m when m['seismic'] is bool =>
          w.withLoads(seismicWall: m['seismic'] as bool),
        _ => w,
      },
  ];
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
