import 'package:astruct/engine/design/aggregate/aggregate_engine.dart';
import 'package:astruct/painters/water_section_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

/// The drawing's numbers, held to the section the sheet prints.
///
/// A canvas cannot be read back, so what is tested is the geometry the painter
/// is handed: the two fibres, the ratio to the limit, and the area the clause's
/// ratio means on this section. If any of them moves, the picture moved with it
/// and this file says so before anybody looks at the drawing.
void main() {
  // b x t = 1000 x 850 mm, N_w 160 kN, M_w 280 kN.m, f_cu 35: the sheet's own
  // section. The stresses are the engine's, worked in the card's own test.
  const WaterSectionGeometry g = WaterSectionGeometry(
    bMm: 1000,
    tMm: 850,
    axialStress: 0.1882,
    bendingStress: 2.3253,
    limitStress: 2.5354,
    rhoMinPercent: 0.30,
    coverMm: 25,
  );

  test('the tension fibre is the two stresses added, Eq [4-88]', () {
    expect(g.tensionFiber, closeTo(2.5135, 0.0001));
  });

  test('the other fibre is the bending part taken off the axial part', () {
    // 0.1882 - 2.3253 = -2.1371: compression at the far face, so the diagram
    // is a line across the whole thickness and not a single number.
    expect(g.otherFiber, closeTo(-2.1371, 0.0001));
  });

  test('the demand uses 99 per cent of the limit, so the line sits inside it', () {
    expect(g.limitRatio, closeTo(0.99136, 0.00001));
    expect(g.limitRatio, lessThan(1.0));
  });

  test('As,min is the clause ratio on this section: 0.30 % of 1000 x 850', () {
    // 0.30/100 x 1000 x 850 = 2550 mm2, per face and direction. The clause
    // states the ratio; this is the area it means here, and the drawing prints
    // it instead of a bar count the engine never designed.
    expect(g.minSteelAreaMm2, closeTo(2550, 0.001));
  });

  test('one scale holds both faces and the limit line', () {
    expect(g.scaleMax, closeTo(2.5354, 0.0001));
  });

  test('the cover is table (4-13) p.4-72: walls column, class 3, fcu above 25', () {
    // The walls column prints 30 mm at f_cu <= 25 and 25 mm above it, and the
    // tank is section 3 by table (4-11). No bar is designed, so the footnote
    // has nothing to raise the cover to.
    final CoverRequirement c =
        wallsCodeCover(exposure: 3, fcu: 35, largestBarMm: 0);
    expect(c.tableMm, 25);
    expect(c.requiredMm, 25);
    expect(c.requiredMm, g.coverMm);
    // And the general column is not the one a wall reads.
    expect(generalCodeCover(exposure: 3, fcu: 35, largestBarMm: 0).tableMm, 30);
  });

  test('a 1000 x 850 strip is drawn nearly square, not as a slab', () {
    expect(g.isNearlySquare, isTrue);
    expect(
      const WaterSectionGeometry(
        bMm: 1000,
        tMm: 200,
        axialStress: 0,
        bendingStress: 0,
        limitStress: 0,
        rhoMinPercent: 0.15,
        coverMm: 25,
      ).isNearlySquare,
      isFalse,
    );
  });
}
