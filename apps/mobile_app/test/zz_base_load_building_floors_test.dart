// A footing takes the building's floors, not the storey the chain was solved on.
//
// `baseLoadOf` multiplied one floor's arriving load by the chain's own `floors`
// and left the building's count to the stage totals. A chain built with a
// one-storey override therefore sized a footing on one floor's load, while the
// footing link beside it carried five floors' worth.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/building_model.dart';
import 'package:astruct/load_chain.dart';

import 'loads_fixture.dart';

BuildingModel _model() => BuildingModel(
      xSpans: const [5, 5, 5],
      ySpans: const [6, 6],
      slabThicknessM: 0.14,
      floors: 5,
      loads: loadsFor(12.853, slabThicknessM: 0.14),
    );

List<ChainFooting> _footings(BuildingModel m) => <ChainFooting>[
      for (final c in m.columns)
        ChainFooting(code: c.id, columnId: c.id, sizeBM: 2.0, sizeLM: 2.0, designedPuKN: 0),
    ];

void main() {
  test('the base load uses the building floors, whatever the chain solves', () {
    final BuildingModel m = _model();
    final LoadChain one = LoadChain.build(m, footings: _footings(m), floorsOverride: 1);
    final LoadChain all = LoadChain.build(m, footings: _footings(m));

    // The chain knows both counts.
    expect(one.floors, 1);
    expect(one.buildingFloors, 5);

    final String code = m.columns.first.id;
    final double perFloor = one
        .arrivingAt(code)
        .where((ChainLink l) => l.from != LoadChain.kSelfWeight)
        .fold(0.0, (double a, ChainLink l) => a + l.loadKN);
    final double own = one
        .arrivingAt(code)
        .where((ChainLink l) => l.from == LoadChain.kSelfWeight)
        .fold(0.0, (double a, ChainLink l) => a + l.loadKN);

    // The one-storey chain's base is the five-storey building's, not one floor's.
    expect(one.baseLoadOf(code), closeTo(perFloor * 5 + own, 1e-6));
    expect(one.baseLoadOf(code), greaterThan(perFloor + own));
    // And it agrees with the chain that was solved on the whole building.
    expect(one.baseLoadOf(code), closeTo(all.baseLoadOf(code), 1e-6));
  });
}
