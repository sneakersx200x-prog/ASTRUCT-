// The dead load on a column, which the footing and the seismic tie were waiting
// for: the same reactions as `reactionKN`, through the line's own dead part.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import '../fixtures/cover_fixture.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

BuildingModel _model() {
  final Project project = Project(name: 'column dead');
  project.put(StorageKey.slabFcu, 30);
  project.put(StorageKey.slabFy, 400);
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 3,
    inputs: ProjectInputs(
      project: project,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

const ColumnsConfig _config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
  fcu: 30,
  fy: 400,
  nFloors: 3,
  hGroundM: 3.0,
  hTypicalM: 3.0,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

void main() {
  test('every column carries a dead load, under its reaction', () {
    final ColumnsDesign d = modelColumnDesign(_model(), const [], _config);
    expect(d.locations, isNotEmpty);
    for (final ColumnLocation l in d.locations) {
      expect(l.deadKN, isNotNull,
          reason: 'C${l.id}: the design holds no dead load');
      expect(l.deadKN!, greaterThan(0), reason: 'C${l.id}');
      expect(l.deadKN!, lessThan(l.reactionKN),
          reason: 'C${l.id}: dead ${l.deadKN} against reaction '
              '${l.reactionKN} - dead cannot exceed the total');
    }
    final ColumnLocation first = d.locations.first;
    // ignore: avoid_print
    print('C${first.id}: reaction ${first.reactionKN.toStringAsFixed(1)} kN, '
        'dead ${first.deadKN!.toStringAsFixed(1)} kN '
        '(${(first.deadKN! / first.reactionKN * 100).toStringAsFixed(1)}%)');
  });

  test('the base dead load is the per-storey one times the storeys', () {
    final BuildingModel m = _model();
    final ColumnsDesign d = modelColumnDesign(m, const [], _config);
    expect(d.locations, isNotEmpty);
    var checked = 0;
    for (var i = 0; i < d.locations.length && i < m.columns.length; i++) {
      final ColumnLocation l = d.locations[i];
      final int storeys = l.floors ?? _config.nFloors!;
      expect(l.baseDeadKN, isNotNull, reason: 'C${l.id}: no base dead load');
      expect(l.baseDeadKN!, closeTo(l.deadKN! * storeys, 1e-9),
          reason: 'C${l.id}: base ${l.baseDeadKN} against ${l.deadKN} x $storeys');
      checked++;
    }
    // ignore: avoid_print
    print('base dead checked on $checked columns, C1 base '
        '${d.locations.first.baseDeadKN!.toStringAsFixed(1)} kN over '
        '${d.locations.first.floors ?? _config.nFloors} storeys');
    expect(checked, greaterThan(0));
  });

  test('the workbook reference holds no split, and says so', () {
    final ColumnsDesign w = workbookReferenceDesign(const ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, ));
    expect(w.locations, isNotEmpty);
    for (final ColumnLocation l in w.locations) {
      expect(l.deadKN, isNull,
          reason: 'the sheet holds one reaction, not a dead part of it');
      expect(l.baseDeadKN, isNull);
    }
  });
}
