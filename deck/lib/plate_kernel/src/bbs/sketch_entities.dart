import '../entity.dart';
import '../geom.dart';
import '../layer.dart';
import 'shape_sketch.dart';

/// The sketch as plate entities, placed at [origin] on the bar-schedule layer.
///
/// This file emits; it does not draw a second geometry. The points come from
/// [sketchBar], which comes from the detailing engine's legs and angles, so a
/// change in the engine's geometry moves the sketch with it.
///
/// One [Poly] and not a run of [Seg]: the bar is one bent bar, and a reader of
/// the plate file (or a DXF importer) should see one bar with three legs, not
/// four lines that happen to touch.
List<Ent> sketchEntities(
  ShapeSketch sketch, {
  required Pt origin,
  String layer = LayerCatalog.rebar,
}) {
  if (sketch.points.length < 2) return const <Ent>[];
  return <Ent>[
    Poly(
      id: Ids.next('sketch'),
      layer: layer,
      points: [for (final p in sketch.points) Pt(origin.x + p.x, origin.y + p.y)],
    ),
  ];
}
