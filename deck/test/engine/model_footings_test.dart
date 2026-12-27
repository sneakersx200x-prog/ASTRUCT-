// A footing with no column has no place, and zero is not a place.
//
// The resolver used to hand an unresolved footing xM = 0, yM = 0 and rely on a
// drawing that skips pads with no column - a skip that did not exist, because
// nothing consumed `pads` at all. Zero is a position like any other: the pad
// lands on the grid origin, which is somewhere an engineer will believe.
//
// Now the pads list holds only footings that stand somewhere, and a footing with
// no column is in `unplaced` with its size and the reason, so it neither
// vanishes nor is drawn at a guess. `modelFootings`, which returned the pads
// alone or null, is gone: a function that can come back empty has to say why.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/design/model/model_footings.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';

const _config = FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  fcu: 25,
  fy: 400,
  serviceRatio: 1.4,
);

FootingInput _input(String code) => FootingInput(
  code: code,
  type: FootingType.interior,
  puKN: 1000,
  columnBMm: 400,
  columnHMm: 400,
  mxKNm: 0,
  myKNm: 0,
);

void main() {
  test('a footing with a column is placed at that column', () {
    final model = BuildingModel(
      // reference() here is not the project's loads: it is a fixed set so the
      // test has a building at all. A test that checks the refusal builds one
      // with no loads on purpose.
      loads: LoadModel.reference(),);
    final design = FootingsDesign(_config, [_input('C1')]);
    final r = footingsOnModel(model, design);
    expect(r.pads, hasLength(1));
    final column = model.columns.firstWhere((c) => c.id == 'C1');
    expect(r.pads.single.xM, column.xM);
    expect(r.pads.single.yM, column.yM);
    expect(r.pads.single.columnId, 'C1');
    expect(r.unplaced, isEmpty);
    expect(r.clean, isTrue);
  });

  test('a footing whose column the model does not have is unplaced, not at zero',
      () {
    final model = BuildingModel(
      // reference() here is not the project's loads: it is a fixed set so the
      // test has a building at all. A test that checks the refusal builds one
      // with no loads on purpose.
      loads: LoadModel.reference(),);
    final design = FootingsDesign(_config, [_input('C1'), _input('C99')]);
    final r = footingsOnModel(model, design);
    expect(r.pads, hasLength(1));
    expect(r.pads.single.id, 'C1');
    final u = r.unplaced.single;
    expect(u.code, 'C99');
    expect(u.reason, contains('no column C99'));
    // It keeps its numbers, so a screen can print the footing it could not place.
    expect(u.widthM, greaterThan(0));
    expect(u.lengthM, greaterThan(0));
    expect(u.depthM, greaterThan(0));
    // And nothing in the pads list is at the origin unless its column is.
    for (final p in r.pads) {
      final c = model.columns.firstWhere((c) => c.id == p.columnId);
      expect(p.xM, c.xM);
      expect(p.yM, c.yM);
    }
    expect(r.clean, isFalse);
  });

  test('a code that names no column at all is unplaced with that reason', () {
    final design = FootingsDesign(_config, [_input('F7')]);
    final r = footingsOnModel(BuildingModel(
      // reference() here is not the project's loads: it is a fixed set so the
      // test has a building at all. A test that checks the refusal builds one
      // with no loads on purpose.
      loads: LoadModel.reference(),), design);
    expect(r.pads, isEmpty);
    expect(r.unplaced.single.reason, contains('names no column'));
  });

  test('two footings on one column are both placed and both reported', () {
    final design = FootingsDesign(_config, [_input('C1'), _input('C1-G1')]);
    final r = footingsOnModel(BuildingModel(
      // reference() here is not the project's loads: it is a fixed set so the
      // test has a building at all. A test that checks the refusal builds one
      // with no loads on purpose.
      loads: LoadModel.reference(),), design);
    expect(r.pads, hasLength(2));
    expect(r.shared['C1'], hasLength(2));
    expect(r.clean, isFalse);
  });
}
