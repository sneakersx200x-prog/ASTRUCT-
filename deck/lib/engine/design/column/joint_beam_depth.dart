// The deepest beam framing into each column, in mm.
//
// A column's clear height is its storey height less the depth of the beams it
// meets - and those beams are not one number for the building. A column with a
// 900 mm transfer beam beside it is a shorter clear column than one with a
// 450 mm beam, and the clear height is what the slenderness ratio is measured
// on. One `beamMaxDepthMm` for the whole building hands every column the same
// clear height, and it errs in the unsafe direction on every column that meets
// no deep beam: a longer clear height would have made it slender and put
// magnification on its moment.
//
// A column with no framing beam is absent from the map, not zero: a zero depth
// is a column with nothing over it, and a column nobody analysed is not that.
import '../loads/beam_loads.dart';
import '../model/building_model.dart';

/// Column code to the deepest beam that frames into it, in mm.
///
/// [depthMmByLine] lets a caller that has already designed the lines hand their
/// depths in; a line missing from it is designed here.
Map<String, double> beamDepthByJoint(
  BuildingModel model, {
  double? fcu,
  double? fy,
  Map<String, int> depthMmByLine = const <String, int>{},
  Map<String, double>? beamFrameMomentKNm,
}) {
  final Map<String, double> out = <String, double>{};
  for (final BeamLine line in model.beamLines) {
    int? depth = depthMmByLine[line.name];
    if (depth == null) {
      depth = designBeamLineWithLoads(
        model,
        line,
        fcu: fcu,
        fy: fy,
        // The same frame moment every other reader of this beam uses, so the
        // depth the column is cleared against is the depth of the beam that
        // was designed.
        frameBeamMomentKNm: beamFrameMomentKNm?[line.name],
      )
          ?.design
          .depthMm
          .round();
    }
    if (depth == null || depth <= 0) continue;
    for (final ColumnNode support in line.supports) {
      final String code = support.id;
      final double? prev = out[code];
      if (prev == null || depth > prev) out[code] = depth.toDouble();
    }
  }
  return out;
}
