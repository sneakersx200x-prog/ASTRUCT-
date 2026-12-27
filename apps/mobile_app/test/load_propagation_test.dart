import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';

import 'app_frame.dart';

import 'package:astruct/building_model.dart';
import 'package:astruct/load_chain.dart';
import 'package:astruct/load_model.dart';

import 'design_beam_weight.dart';

// A thicker slab is a heavier building, and the weight has to arrive at every
// element below it.
//
// The self weight used to be a stored 3.500 kN/m2 inside the areal total, so
// changing the thickness from 140 to 160 moved nothing: the number that the
// beams, columns, footings and soil were all sized on did not know what the
// slab was. This is the test that says it does now.
void main() {
  BuildingModel modelAt(double thicknessM) => BuildingModel(
    xSpans: const [5, 5, 5],
    ySpans: const [6, 6],
    floors: 5,
    slabThicknessM: thicknessM,
    loads: LoadModel.reference(slabThicknessM: thicknessM),
  );

  List<ChainFooting> footingsFor(BuildingModel m) => [
    for (final c in m.columns)
      ChainFooting(
        code: c.id,
        columnId: c.id,
        sizeBM: 1.25,
        sizeLM: 1.25,
        designedPuKN: 0,
      ),
  ];

  test('the self weight is the thickness times 25, not a stored total', () {
    expect(
      LoadModel.reference(slabThicknessM: 0.14).slabSelfKnm2!,
      closeTo(3.5, 1e-9),
    );
    expect(
      LoadModel.reference(slabThicknessM: 0.16).slabSelfKnm2!,
      closeTo(4.0, 1e-9),
    );
    expect(
      LoadModel.reference(slabThicknessM: 0.14).factoredKnm2,
      closeTo(12.853, 1e-9),
    );
    expect(
      LoadModel.reference(slabThicknessM: 0.16).factoredKnm2,
      closeTo(13.553, 1e-9),
    );
  });

  test(
    '160 mm instead of 140 moves the slab, the beam, the column, the footing '
    'and the soil',
    () {
      final thin = modelAt(0.14);
      final thick = modelAt(0.16);
      final a = LoadChain.build(thin, footings: footingsFor(thin));
      final b = LoadChain.build(thick, footings: footingsFor(thick));

      // +0.7 kN/m2 on every square metre of every floor.
      expect(b.panelTotalKN! - a.panelTotalKN!, closeTo(180 * 0.7, 1e-6));
      // A beam: its share of the panel grows with the same 0.7.
      final inA = a.arrivingAt('B1').fold(0.0, (x, l) => x + l.loadKN);
      final inB = b.arrivingAt('B1').fold(0.0, (x, l) => x + l.loadKN);
      // The panel share grows by 6.25 x 0.7 = 4.375, and the beam's own weight
      // falls by 0.25 x 0.02 x 25 x 5 = 0.625 of concrete over the same span,
      // which is 1.4 x 0.625 = 0.875 in the design chain: 3.5 net.
      expect(inB - inA, closeTo(3.5, 1e-6));
      // A corner column, 7.5 m2: +5.25 kN a floor.
      // A column's reaction grows with the same 0.7 on the area it takes from
      // the two lines it ends.
      final colA = a.arrivingAt('C1').fold(0.0, (x, l) => x + l.loadKN);
      final colB = b.arrivingAt('C1').fold(0.0, (x, l) => x + l.loadKN);
      // Two effects, in opposite directions, and the chain carries both. Worked
      // from the geometry, line by line:
      //
      //   X line (5 m spans): the corner takes one 45 degree triangle a span,
      //   6.25 m2, so the extra 0.7 adds 0.7 x 6.25 = 4.375 kN over 5 m, which
      //   is 0.875 kN/m; the end reaction is 0.4 w L = +1.75 kN. The beam's own
      //   weight falls by 0.25 x 0.02 x 25 = 0.125 kN/m, at the dead factor
      //   0.175, which is 0.4 x 0.175 x 5 = -0.35. Net +1.4.
      //   Y line (6 m spans): the trapezoid is 8.75 m2, so 0.7 x 8.75 = 6.125
      //   over 6 m, 1.0208333 kN/m; the end reaction is 0.375 w L = +2.296875.
      //   The same 0.175 kN/m gives 0.375 x 0.175 x 6 = -0.39375. Net
      //   +1.903125.
      //
      // 1.4 + 1.903125 = 3.303125. It was 3.515625 while the beam's own weight
      // entered at 1.0, when the giveback was 0.859375 instead of 1.203125.
      expect(colB - colA, closeTo(3.303125, 1e-6));
      // The footing and the soil take the whole difference over five floors.
      // The slabs add 630 kN over five floors, and the beams give some of it
      // back: the thicker slab leaves 20 mm less net depth under it, so the
      // beams weigh less, by 0.25 x 0.02 x 25 = 0.125 kN/m of every line over
      // every floor. How much that is depends on the depth the design gives
      // the lines, so it is worked from the two models rather than written
      // down: 58.125 at the provisional 700 mm, and 34.6875 at the 500 mm the
      // number here used to be pinned to.
      // At the dead factor, because that weight is dead load and the chain now
      // carries it at 1.4: 1.4 x 58.125 = 81.375 at the provisional 700 mm.
      final giveBack =
          5 *
          thin.deadFactor *
          (beamWeightPerFloor(thin) - beamWeightPerFloor(thick));
      expect(giveBack, greaterThan(0));
      expect(b.soilTotalKN - a.soilTotalKN, closeTo(630 - giveBack, 1e-6));
      expect(a.differenceKN, closeTo(0, 1e-6));
      expect(b.differenceKN, closeTo(0, 1e-6));
    },
  );

  test('the app reads the load from the thickness the project holds', () {
    AppState.instance.startProjectIfNone('thickness test');
    // The seven loads are his, and the design load is their result: a project
    // with none of them has no design load at all.
    enterLoads();
    AppState.instance.setGeometry(
      xSpans: const [5, 5, 5],
      ySpans: const [6, 6],
      floors: 5,
      storeyHeightM: 3.1,
      slabThicknessM: 0.16,
    );
    final model = AppState.instance.model;
    expect(model.slabThicknessM, closeTo(0.16, 1e-9));
    // 1.4 x (4.000 + 3.395) + 1.6 x 2.000 = 13.553
    expect(model.designLoadKnm2, closeTo(13.553, 1e-9));
    AppState.instance.setGeometry(
      xSpans: const [5, 5, 5],
      ySpans: const [6, 6],
      floors: 5,
      storeyHeightM: 3.1,
      slabThicknessM: 0.14,
    );
    expect(AppState.instance.model.designLoadKnm2, closeTo(12.853, 1e-9));
  });
}
