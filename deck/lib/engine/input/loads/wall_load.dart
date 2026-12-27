// A wall's weight per square metre of wall, from the brick and the plaster.
//
// The reference load model carries 11.024 / 2.96 = 3.72 kN/m2, which is one
// number standing for every wall. A clay wall at 250 mm is 4.50 kN/m2 before
// its plaster and a light block wall at 200 mm is 2.60, so the one number is
// not a simplification - it is a different wall on most projects.
//
// The weight is computed, not entered:
//
//   brick density x thickness  +  plaster on both faces x mortar density
//
// with the brick density from table (1-3) printed p.19 (or, for solid clay,
// the trade figure the table does not carry) and the mortar from the same
// table printed p.20.
import '../materials/material_tables.dart';

/// The faces a wall is plastered on. Two is the ordinary case; a wall against
/// the ground or a fair-faced one has fewer, and the count is the caller's.
const int kPlasteredFaces = 2;

/// kN per square metre of wall.
///
/// [thicknessMm] is the wall's thickness, [plasterMm] the thickness of the
/// plaster on one face. A zero plaster thickness is a wall with no plaster and
/// is allowed; a negative one is not a thickness and is refused.
double? wallLoadKnm2({
  required BrickType brick,
  required double thicknessMm,
  required double plasterMm,
  int plasteredFaces = kPlasteredFaces,
}) {
  if (thicknessMm <= 0 || plasterMm < 0 || plasteredFaces < 0) return null;
  final masonry = brick.densityKnM3 * thicknessMm / 1000;
  final plaster =
      plasteredFaces * (plasterMm / 1000) * kMortarDensityKnM3;
  return masonry + plaster;
}
