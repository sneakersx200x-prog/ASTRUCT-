// Which beams meet a column, for Eq [6-35].
//
// alpha is a joint's ratio: the columns that meet it over the beams that meet
// it. The end-case table gives one alpha for the whole building, so a corner
// column with two beams and an interior column with four read the same number -
// and the effective length of every column in the building is then a length
// that belongs to one of them.
//
// This is the joint: the lines that cross the column's grid point, and the span
// of each that touches it. The line's own [BeamLine.gridIndex] answers the
// grid question, and [BeamLine.name] does not: a banded line is called
// `X2@3-5` and only `plainName` is `X2`, so a reader keyed on `name` takes the
// wrong beam in silence.
import '../model/building_model.dart';
import 'effective_length.dart';

/// The beams framing into the column at grid (i, j), as Eq [6-35] needs them.
///
/// A span counts when it touches the column's own coordinate on its line: an
/// interior column gets the span on each side, a corner column the two that
/// reach it. A line whose section is not known contributes nothing - a beam
/// with no I is not a stiffness, and inventing one would be a number nobody
/// sized.
List<BeamAtJoint> beamsAtColumn(
  BuildingModel model,
  int i,
  int j, {
  double? widthMm,
  Map<String, double>? depthPerLine,
  // The depth to read a line at when the design has not sized it yet: a model
  // with no loads has no beam design, and returning no beams for it would read
  // as a joint with nothing framing into it - the opposite of what the drawing
  // shows. The caller says which provisional depth it is using, so the ratio
  // computed from it can say so too.
  double? provisionalDepthMm,
}) {
  final double width = widthMm ?? model.beamWidthM * 1000;
  if (width <= 0) return const <BeamAtJoint>[];
  final Map<String, double> depths = depthPerLine ?? model.beamDepthPerLine;
  final ColumnNode? column = model.columns
      .where((ColumnNode c) => c.i == i && c.j == j)
      .cast<ColumnNode?>()
      .firstWhere((ColumnNode? c) => true, orElse: () => null);
  if (column == null) return const <BeamAtJoint>[];
  final List<BeamAtJoint> out = <BeamAtJoint>[];
  for (final BeamLine line in model.beamLines) {
    // The grid question is gridIndex's, and the axis decides which index the
    // column's own i or j is compared with.
    final int onLine = line.alongX ? column.j : column.i;
    if (line.gridIndex != onLine) continue;
    final double? depthMm = depths[line.name] ?? provisionalDepthMm;
    if (depthMm == null || depthMm <= 0) continue;
    final double at = line.alongX ? column.xM : column.yM;
    for (final BeamNode beam in line.beams) {
      final double start = beam.startM;
      final double end = start + beam.spanM;
      final bool touches = at >= start - 1e-6 && at <= end + 1e-6;
      if (!touches || beam.spanM <= 0) continue;
      out.add(
        BeamAtJoint(
          inertiaMm4: width * depthMm * depthMm * depthMm / 12,
          spanMm: beam.spanM * 1000,
        ),
      );
    }
  }
  return out;
}
