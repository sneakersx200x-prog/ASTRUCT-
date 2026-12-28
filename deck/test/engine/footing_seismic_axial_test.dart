// The footing's seismic axial: 0.90 D - Ev, with the vertical action carried
// down the columns in proportion to the dead each one brings.
//
// The two numbers that judge the wiring: a corner column and an interior column
// must not land on the same axial, and the shares must add back to Ev exactly.
// And with no dead, or no use, there is no number - not a zero.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';

const _config = FootingsConfig(
  qAllow: 250,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: 1.4,
);

/// His 15 x 12 m plan: three 5 m bays by two 6 m bays, five floors.
BuildingModel _model() {
  final project = Project(name: 'footing seismic');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  return BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

void main() {
  final model = _model();
  const ev = 200.0;
  final withCase = footingsForModel(
    model,
    config: _config,
    topEndCase: ColumnEndCase.one,
    bottomEndCase: ColumnEndCase.one,
    seismicEvKN: ev,
    use: BuildingUse.residential,
  );

  test('the footings carry a dead at the base', () {
    expect(withCase.inputs, isNotEmpty);
    for (final i in withCase.inputs) {
      expect(i.deadKN, isNotNull, reason: i.code);
      expect(i.deadKN, greaterThan(0), reason: i.code);
    }
  });

  test('a corner column and an interior column do not get the same axial', () {
    final corner = withCase.inputs.firstWhere(
      (i) => i.type == FootingType.corner,
    );
    final interior = withCase.inputs.firstWhere(
      (i) => i.type == FootingType.interior,
    );
    expect(corner.deadKN!, lessThan(interior.deadKN!));
    expect(corner.seismicAxialKN, isNotNull);
    expect(interior.seismicAxialKN, isNotNull);
    expect(
      (corner.seismicAxialKN! - interior.seismicAxialKN!).abs(),
      greaterThan(1.0),
      reason: 'a corner and an interior column are not one number',
    );
    expect(corner.seismicAxialKN!, lessThan(interior.seismicAxialKN!));
  });

  test('the shares add back to Ev', () {
    final deadTotal = withCase.inputs.fold<double>(
      0,
      (a, i) => a + (i.deadKN ?? 0),
    );
    final axialSum = withCase.inputs.fold<double>(
      0,
      (a, i) => a + (i.seismicAxialKN ?? 0),
    );
    expect(axialSum, closeTo(0.90 * deadTotal - ev, 1e-6));
  });

  test('no use, no number', () {
    final noUse = footingsForModel(
      model,
      config: _config,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      seismicEvKN: ev,
    );
    for (final i in noUse.inputs) {
      expect(i.seismicAxialKN, isNull, reason: i.code);
    }
  });

  test('no Ev, no number', () {
    final noEv = footingsForModel(
      model,
      config: _config,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      use: BuildingUse.residential,
    );
    for (final i in noEv.inputs) {
      expect(i.seismicAxialKN, isNull, reason: i.code);
      expect(i.deadKN, isNotNull, reason: 'the dead is still a recorded fact');
    }
  });
}
