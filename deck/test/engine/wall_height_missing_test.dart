// A wall with no clear height has no line load, and the frame says so.
//
// The clear height is the storey height less the deepest beam on the wall's
// line. Until the frame's per-joint depths are wired, a caller passes null -
// and null is not zero. Zero says the exterior lines carry no wall, which makes
// every beam on them lighter than the building is; the reference workbook's
// 2.96 m was a height for a building nobody described. Either way the number
// would be inherited by the whole frame.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/misc/frame_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';

LoadsInputs _inputs() => const LoadsInputs(
  gConc: 25,
  tSlab: 140,
  finishes: 1.5,
  plaster: 0.5,
  partitions: 1.0,
  extra: 0.5,
  roofFinishes: 2.0,
  live: 2.0,
  roofLive: 1.5,
);

BuildingModel _model({double? wallHeightM = 2.96}) => BuildingModel(
  xSpans: const <double>[5, 5],
  ySpans: const <double>[6, 6],
  floors: 5,
  columnSideM: 0.50,
  beamWidthM: 0.25,
  slabThicknessM: 0.14,
  loads: LoadModel.of(
    _inputs(),
    slabThicknessM: 0.14,
    wallKnm2: 4.59,
    wallHeightM: wallHeightM,
  ),
);

void main() {
  group('a wall height that is known', () {
    test('gives the line load the frame and the beams read', () {
      final BuildingModel m = _model();
      expect(m.loads!.wallKnm, closeTo(4.59 * 2.96, 1e-9));
      expect(m.wallLoadKNm, closeTo(13.5864, 1e-4));
      expect(FrameLoadInputs.ofLoads(m.loads), isNotNull);
    });

    test('and moving the height moves the line load', () {
      final double low = _model(wallHeightM: 2.96).wallLoadKNm!;
      final double high = _model(wallHeightM: 3.40).wallLoadKNm!;
      expect(high, greaterThan(low));
      expect(high, closeTo(4.59 * 3.40, 1e-9));
    });
  });

  group('a wall height nobody worked out', () {
    test('has no line load, and is not a zero', () {
      final BuildingModel m = _model(wallHeightM: null);
      expect(m.loads!.wallKnm, isNull);
      expect(m.wallLoadKNm, isNull);
      // Zero would be a wall that weighs nothing and a frame that carries it.
      expect(m.wallLoadKNm, isNot(0.0));
      // And the null carries its reason: a height nobody worked out, named,
      // not a silent null the reader has to go looking for.
      expect(m.loads!.wallHeightMissing, isNotNull);
      expect(m.loads!.wallHeightMissing, contains('clear height'));
    });

    test('and the frame refuses rather than loading it as no wall', () {
      expect(FrameLoadInputs.ofLoads(_model(wallHeightM: null).loads), isNull);
    });

    test('and the refusal names the wall, not the loads', () {
      final BuildingModel m = _model(wallHeightM: null);
      final String? why = beamLineRefusal(m, m.beamLines.first, fcu: 30, fy: 400);
      expect(why, isNotNull);
      expect(why, contains('wall'));
      expect(why, contains('clear height'));
    });
  });
}
