// The pile plates, from the caps the engine designed.
//
// The kernel composes a plate from views; the caps engine designs caps from the
// columns and the ground. This is the one place the two meet, so a mark on S-04
// and the cap S-03B details are the same cap - not two lists that look alike.
//
// Nothing here decides a number: the count, the diameter, the centres and the
// bars are the design's own, and a cap the model has no column for is left out
// of the plan (S-04 says how many) rather than drawn at the origin.
import '../../engine/design/foundation/pile_cap_from_model.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/model/model_footings.dart' show columnNumberIn, gridLines;
import '../src/generators/pile_plates.dart';

/// The axis positions in millimetres, from the model's own spans.
List<double> pileAxisXmm(BuildingModel model) =>
    gridLines(model.xSpans).map((double m) => m * 1000).toList();

List<double> pileAxisYmm(BuildingModel model) =>
    gridLines(model.ySpans).map((double m) => m * 1000).toList();

/// The caps S-04 draws, and the codes it could not place.
({List<PilePlanCap> caps, List<String> unplaced}) pilePlanCapsOf(
  BuildingModel model,
  List<PileCapAtColumn> designed,
) {
  final byId = <String, ColumnNode>{
    for (final ColumnNode c in model.columns) c.id: c,
  };
  final caps = <PilePlanCap>[];
  final unplaced = <String>[];
  for (final PileCapAtColumn c in designed) {
    final int? n = columnNumberIn(c.column);
    final ColumnNode? column = n == null ? null : byId['C$n'];
    if (column == null) {
      unplaced.add(c.column);
      continue;
    }
    caps.add(
      PilePlanCap(
        mark: c.column,
        xMm: column.xM * 1000,
        yMm: column.yM * 1000,
        lengthMm: c.lengthMm,
        widthMm: c.widthMm,
        pileDiameterMm: c.input.pileDiameterMm,
        pileFractions: c.geometry.fractions,
        pileLengthM: c.pileLengthM,
        leastSpacingMm: c.geometry.leastSpacingMm,
        overLimit: c.fails,
      ),
    );
  }
  return (caps: caps, unplaced: unplaced);
}

/// One cap's detail, as S-03B prints it.
PileCapPlate pileCapPlateOf(PileCapAtColumn c) => PileCapPlate(
  mark: c.column,
  lengthMm: c.lengthMm,
  widthMm: c.widthMm,
  thicknessMm: c.thicknessMm,
  coverMm: c.input.coverMm,
  pileDiameterMm: c.input.pileDiameterMm,
  pileFractions: c.geometry.fractions,
  columnBMm: c.input.columnXMm,
  columnHMm: c.input.columnYMm,
  barsX: c.result?.barCount ?? 0,
  barsY: c.result?.barCount ?? 0,
  bottomBarMm: c.input.bottomBarMm,
  topBarMm: c.result == null ? 16 : c.input.bottomBarMm,
);
