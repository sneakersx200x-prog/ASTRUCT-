// The dead load on a column, which the footing and the seismic tie were waiting
// for: the same reactions as `reactionKN`, through the line's own dead part.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

BuildingModel _model() {
  final Project project = Project(name: 'column dead');
  project.setValue('slab', 'fcu', 30);
  project.setValue('slab', 'fy', 400);
  return BuildingModel(
        loads: LoadModel.reference(),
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
    final ColumnsDesign d = modelColumnDesign(_model(), _config);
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

  test('the workbook reference holds no split, and says so', () {
    final ColumnsDesign w = workbookReferenceDesign(const ColumnsConfig());
    expect(w.locations, isNotEmpty);
    for (final ColumnLocation l in w.locations) {
      expect(l.deadKN, isNull,
          reason: 'the sheet holds one reaction, not a dead part of it');
    }
  });
}
