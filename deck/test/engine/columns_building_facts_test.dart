// The column config holds building data, and a building has to state it.
//
// A storey count, a storey height, a cover and a beam depth are the building's
// numbers. The engine used to default them to five storeys at 3.5 and 3.0, so a
// seven-storey model was designed as a five-storey one and no card said so.
// They are now nullable with no default: the model fills them, and a config
// that has none is refused by name instead of being designed on the engine's
// own building.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

BuildingModel _building({required int floors, required double ground}) =>
    BuildingModel(
      xSpans: <double>[5, 5],
      ySpans: <double>[6],
      floors: floors,
      storeyHeightM: 3.0,
      // One height per storey: the model treats a list that disagrees with the
      // floor count as no height list at all, which is the model's own rule.
      storeyHeights: <double>[ground, for (int i = 1; i < floors; i++) 3.0],
      columnSideM: 0.5,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
      // The project's grades and bar diameter, as the slab screen writes them.
      inputs: ProjectInputs(
        project: Project(
          name: 'building',
          modules: <String, Map<String, dynamic>>{
            'slab': <String, dynamic>{'fcu': 30, 'fy': 400, 'barDia': 16},
          },
        ),
      ),
    );

void main() {
  test('eight storeys at 4.2 m are not five storeys at 3.5 m', () {
    final tall = modelColumnDesign(
      _building(floors: 8, ground: 4.2),
      const ColumnsConfig(fcu: 30, fy: 400),
    );
    final short = modelColumnDesign(
      _building(floors: 5, ground: 3.5),
      const ColumnsConfig(fcu: 30, fy: 400),
    );
    expect(tall.groups, isNotEmpty);
    expect(short.groups, isNotEmpty);
    final List<int> tallSizes = <int>[for (final g in tall.groups) g.group];
    final List<int> shortSizes = <int>[for (final g in short.groups) g.group];
    expect(tallSizes, isNot(shortSizes));
  });

  test('a config with no storeys says so, instead of designing five', () {
    const ColumnsConfig empty = ColumnsConfig();
    expect(empty.missing, contains('columns.missing.floors'));
    expect(empty.missing, contains('columns.missing.cover'));
    expect(empty.missing, contains('columns.missing.barDia'));
    expect(empty.missing, contains('columns.missing.hGround'));
    // And a design on it is empty, not a design of a building nobody stated.
    final ColumnsDesign d = ColumnsDesign(empty, const <ColumnLocation>[]);
    expect(d.groups, isEmpty);
  });

  test('the model fills the building facts into the config', () {
    final BuildingModel b = _building(floors: 8, ground: 4.2);
    final ColumnsDesign d = modelColumnDesign(
      b,
      const ColumnsConfig(fcu: 30, fy: 400),
    );
    expect(d.config.nFloors, 8);
    expect(d.config.hGroundM, 4.2);
    expect(d.config.hTypicalM, 3.0);
  });
}
