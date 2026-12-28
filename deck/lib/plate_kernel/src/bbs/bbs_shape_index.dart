import '../entity.dart';
import 'shape_sketch.dart';
import '../geom.dart';
import 'sketch_entities.dart';

/// The bar's geometry for a mark, keyed by the mark the schedule prints.
///
/// `BarRow` carries the shape's NAME (`crank`, `straight`), not its legs and
/// angles. The legs and angles live in the detailing engine, so they come here
/// as data the caller passes in - this file does not reach into the engine, and
/// it does not guess a leg length.
class BarShapeIndex {
  const BarShapeIndex(this._byMark);

  final Map<String, BarShape> _byMark;

  /// Builds the index from the detailing marks: their mark, their shape name
  /// and the engine's own cut-length breakdown.
  factory BarShapeIndex.fromDetailing(
    Iterable<BarShapeSource> marks, {
    required double slopeDeg,
  }) {
    final map = <String, BarShape>{};
    for (final m in marks) {
      final s = shapeFromDetailing(
        shape: m.shape,
        breakdown: m.breakdown,
        slopeDeg: slopeDeg,
      );
      if (s != null) map[m.mark] = s;
    }
    return BarShapeIndex(map);
  }

  BarShape? operator [](Object mark) => _byMark['$mark'];

  /// Why a mark has no sketch, in words that name the gap - or null when it
  /// has one.
  String? problemFor(Object mark) => _byMark.containsKey('$mark')
      ? null
      : 'the detailing data does not carry this bar\'s legs and turns';

  Iterable<String> get marks => _byMark.keys;
}

/// What the index needs from one detailing mark.
class BarShapeSource {
  const BarShapeSource({
    required this.mark,
    required this.shape,
    this.breakdown,
  });

  final String mark;
  final String shape;
  final String? breakdown;
}

/// The prims a schedule's drawing cell gets for one row: one polyline in the
/// box the table gives, or nothing when the data does not carry the bar.
List<Ent> sketchPrimsFor(
  Object mark,
  BarShapeIndex index, {
  required double widthMm,
  required double heightMm,
}) {
  final shape = index[mark];
  if (shape == null) return const <Ent>[];
  final r = sketchBar(shape, widthMm: widthMm, heightMm: heightMm);
  if (!r.hasSketch) return const <Ent>[];
  // The table centres the prims in its cell, so the sketch's own box starts at
  // zero and the table does the placing.
  return sketchEntities(r.sketch!, origin: Pt.zero);
}
