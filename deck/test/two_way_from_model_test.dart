// A two-way panel taken from the model: its spans from the grid, its load from
// the chain, its continuity from where it sits.
//
// 5.00 x 6.00 m panel, five floors, solid clay walls, live 2.00. The load the
// design uses is the one the loads carry, and the test proves that by changing
// the live load and watching the steel move.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/design/slab/two_way_from_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';

LoadsInputs _inputs(double live) => LoadsInputs(
  gConc: 25,
  tSlab: 140,
  finishes: 1.5,
  plaster: 0.5,
  partitions: 1.0,
  extra: 0.5,
  roofFinishes: 2.0,
  live: live,
  roofLive: 1.5,
);

BuildingModel _model({double live = 2.0}) => BuildingModel(
  xSpans: const <double>[5, 5],
  ySpans: const <double>[6, 6],
  floors: 5,
  columnSideM: 0.50,
  beamWidthM: 0.25,
  slabThicknessM: 0.14,
  loads: LoadModel.of(
    _inputs(live),
    slabThicknessM: 0.14,
    wallKnm2: 5.34,
    wallHeightM: 2.96,
  ),
);

void main() {
  test('the panel takes its spans from the grid, short side first', () {
    final d = twoWayPanelFromModel(_model(), i: 0, j: 0, fcu: 30, fy: 400)!;
    expect(d.shortSpan, 5.0);
    expect(d.longSpan, 6.0);
    expect(d.twoWay, isTrue);
  });

  test('the steel is a number in both directions, not a not-computed row', () {
    final d = twoWayPanelFromModel(_model(), i: 0, j: 0, fcu: 30, fy: 400)!;
    expect(d.asPosShort, greaterThan(0));
    expect(d.asPosLong, greaterThan(0));
    expect(d.asMinPerMetreMm2, greaterThan(0));
  });

  test('a heavier live load gives more steel: the design uses the entered load', () {
    final light = twoWayPanelFromModel(_model(live: 2.0), i: 0, j: 0, fcu: 30, fy: 400)!;
    final heavy = twoWayPanelFromModel(_model(live: 6.0), i: 0, j: 0, fcu: 30, fy: 400)!;
    expect(heavy.mPosShort, greaterThan(light.mPosShort));
    expect(heavy.asPosShort, greaterThanOrEqualTo(light.asPosShort));
  });

  test('a model with no loads has no panel', () {
    final model = BuildingModel(
      xSpans: const <double>[5, 5],
      ySpans: const <double>[6, 6],
      floors: 5,
      columnSideM: 0.50,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
    );
    expect(twoWayPanelFromModel(model, i: 0, j: 0, fcu: 30, fy: 400), isNull);
  });

  test('a grid position that is not there is not a panel', () {
    expect(twoWayPanelFromModel(_model(), i: 5, j: 0, fcu: 30, fy: 400), isNull);
  });
  test('a corner panel has two continuous sides, an edge three, the middle four', () {
    // A 2 x 2 grid: all four panels are corners. A 3 x 3 grid: the four corner
    // panels have none, the four edge panels one, the middle one four.
    final grid3 = BuildingModel(
      xSpans: const <double>[4, 4, 4],
      ySpans: const <double>[4, 4, 4],
      floors: 5,
      columnSideM: 0.50,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
      loads: _model().loads,
    );
    final corner = twoWayPanelFromModel(grid3, i: 0, j: 0, fcu: 30, fy: 400)!;
    final edge = twoWayPanelFromModel(grid3, i: 1, j: 0, fcu: 30, fy: 400)!;
    final middle = twoWayPanelFromModel(grid3, i: 1, j: 1, fcu: 30, fy: 400)!;
    // Corner: two neighbours (right and up), so two continuous sides.
    expect(corner.continuousEdgeCount, 2);
    // Edge: three neighbours.
    expect(edge.continuousEdgeCount, 3);
    // Middle: panels on all four sides.
    expect(middle.continuousEdgeCount, 4);
  });

  test('a bay twice as long as it is wide is designed one-way', () {
    // 3.00 x 8.00 m: L/S = 2.67, so the two-way tables do not apply and the
    // panel is designed on its short side as a one-metre strip.
    final model = BuildingModel(
      xSpans: const <double>[3, 3],
      ySpans: const <double>[8, 8],
      floors: 5,
      columnSideM: 0.50,
      beamWidthM: 0.25,
      slabThicknessM: 0.16,
      loads: _model().loads,
    );
    final two = twoWayPanelFromModel(model, i: 0, j: 0, fcu: 30, fy: 400);
    expect(two == null || !two.twoWay, isTrue,
        reason: 'a 3.00 x 8.00 bay is not a two-way panel');
    final one = oneWayPanelFromModel(model, i: 0, j: 0, fcu: 30, fy: 400)!;
    expect(one.applicable, isTrue);
    expect(one.asPos, greaterThan(0));
    expect(one.asMinPerMetreMm2, greaterThan(0));
  });

  test('the one-way steel moves with the live load too', () {
    final light = BuildingModel(
      xSpans: const <double>[3, 3],
      ySpans: const <double>[8, 8],
      floors: 5,
      columnSideM: 0.50,
      beamWidthM: 0.25,
      slabThicknessM: 0.16,
      loads: _model(live: 2.0).loads,
    );
    final heavy = BuildingModel(
      xSpans: const <double>[3, 3],
      ySpans: const <double>[8, 8],
      floors: 5,
      columnSideM: 0.50,
      beamWidthM: 0.25,
      slabThicknessM: 0.16,
      loads: _model(live: 6.0).loads,
    );
    final a = oneWayPanelFromModel(light, i: 0, j: 0, fcu: 30, fy: 400)!;
    final b = oneWayPanelFromModel(heavy, i: 0, j: 0, fcu: 30, fy: 400)!;
    expect(b.mPos, greaterThan(a.mPos));
  });

  test('the last bay in each direction is a bay, not an out-of-range index', () {
    // A 2 x 2 grid is two spans each way, so it has four bays and the last one
    // is (1, 1). The guard was `i + 1 >= xSpans.length`, which refused every
    // bay whose index was the last span - three of these four - while the
    // continuity line beside it counted those same neighbours correctly.
    final BuildingModel m = _model();
    for (int i = 0; i < 2; i++) {
      for (int j = 0; j < 2; j++) {
        expect(twoWayPanelFromModel(m, i: i, j: j, fcu: 30, fy: 400),
            isNotNull, reason: 'bay ($i, $j) must be designed');
      }
    }
    // And a bay past the last span is still refused, rather than designed on a
    // span that is not there.
    expect(twoWayPanelFromModel(m, i: 2, j: 0, fcu: 30, fy: 400), isNull);
    expect(oneWayPanelFromModel(m, i: 0, j: 2, fcu: 30, fy: 400), isNull);
  });

}
