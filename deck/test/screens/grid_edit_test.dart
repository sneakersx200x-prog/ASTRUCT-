// The grid on an existing project: the bays and the floors can be changed, and
// a change that puts work outside the new outline says so before it is written.
//
// The defect this answers: xSpans, ySpans and floors were written when the
// project was created and never again, so an engineer could not add a floor or
// change a bay on his own building.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/screens/project_data/grid_editor.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _project() => Project(
      name: 'grid',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5],
          'ySpans': <double>[6, 6],
          'floors': 2,
          'storeyHeights': <double>[3.0, 3.0],
        },
        'walls': <String, dynamic>{
          'rows': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'W1',
              'x0': 0.0,
              'y0': 0.0,
              'x1': 5.0,
              'y1': 0.0,
              't': 250,
              'h': 3000,
              'level': 0,
            },
            <String, dynamic>{
              'id': 'W2',
              'x0': 6.0,
              'y0': 0.0,
              'x1': 10.0,
              'y1': 0.0,
              't': 250,
              'h': 3000,
              'level': 0,
            },
          ],
        },
      },
    );

const SeismicInput _seismic = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.0, deadKN: 4200, liveKN: 1400),
    SeismicStorey(heightM: 3.0, deadKN: 3900, liveKN: 900),
  ],
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

/// The same building, with a seismic table and two pieces of furniture.
Project _loaded() {
  final Project p = _project();
  p.modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(_seismic),
  };
  p.modules[kPlanModule] = <String, dynamic>{
    kItemRowsKey: <Map<String, dynamic>>[
      <String, dynamic>{'id': 'F1', 'kind': 'desk', 'level': 0},
      <String, dynamic>{'id': 'F2', 'kind': 'bed', 'level': 1},
    ],
  };
  return p;
}

void main() {
  test('a wall outside the shortened grid is named, one inside is not', () {
    final List<String> impacts = gridChangeImpacts(
      _project(),
      xSpans: <double>[5],
      ySpans: <double>[6, 6],
      floors: 2,
    );
    expect(impacts.any((String s) => s.contains('W2')), isTrue,
        reason: 'W2 runs to 14 m on a 5 m grid and has to be named');
    expect(impacts.any((String s) => s.contains('W1')), isFalse,
        reason: 'W1 ends at 10 m and still fits');
  });

  test('a removed floor is named', () {
    final List<String> impacts = gridChangeImpacts(
      _project(),
      xSpans: <double>[5, 5],
      ySpans: <double>[6, 6],
      floors: 1,
    );
    expect(impacts.length, 1);
    expect(impacts.single.contains('2'), isTrue);
  });

  test('a grid that only grows displaces nothing', () {
    final List<String> impacts = gridChangeImpacts(
      _project(),
      xSpans: <double>[5, 5, 5],
      ySpans: <double>[6, 6],
      floors: 4,
    );
    expect(impacts, isEmpty);
  });

  test('a removed floor with a seismic load on it is named with the load', () {
    final List<String> impacts = gridChangeImpacts(
      _loaded(),
      xSpans: <double>[5, 5],
      ySpans: <double>[6, 6],
      floors: 1,
    );
    expect(impacts.any((String s) => s.contains('seismic')), isTrue,
        reason: 'the second storey carries 3900 kN dead and 900 kN live');
    expect(impacts.any((String s) => s.contains('3900')), isTrue,
        reason: 'the load is printed, not only the storey number');
  });

  test('furniture on a removed floor is named', () {
    final List<String> impacts = gridChangeImpacts(
      _loaded(),
      xSpans: <double>[5, 5],
      ySpans: <double>[6, 6],
      floors: 1,
    );
    expect(impacts.any((String s) => s.contains('bed')), isTrue,
        reason: 'the bed stands on floor 2, which is the one being removed');
    expect(impacts.any((String s) => s.contains('desk')), isFalse,
        reason: 'the desk stands on the ground floor and stays');
  });

  test('a height the engineer typed survives a change in the floor count', () {
    // The floors page sets the first storey to 4.2 m. Changing the number of
    // floors must move the length of the list and nothing else: a grid editor
    // that rewrote the heights would silently undo his work, and no screenshot
    // of the page would show it.
    final Project p = _project();
    p.put(StorageKey.modelStoreyHeights, <double>[4.2, 3.0]);

    writeGrid(p, xSpans: <double>[5, 5], ySpans: <double>[6, 6], floors: 3);
    expect(p.numbersAt(StorageKey.modelStoreyHeights, const <double>[]),
        <double>[4.2, 3.0, 3.0],
        reason: 'the third storey takes the last height; the first keeps 4.2');

    writeGrid(p, xSpans: <double>[5, 5], ySpans: <double>[6, 6], floors: 2);
    expect(p.numbersAt(StorageKey.modelStoreyHeights, const <double>[]),
        <double>[4.2, 3.0],
        reason: 'dropping a floor drops the last height, not the typed one');
  });

  test('the grid the page writes is the grid the model reads', () {
    final Project p = _project();
    writeGrid(p, xSpans: <double>[4, 4, 4], ySpans: <double>[7], floors: 3);
    expect(p.numbersAt(StorageKey.modelXSpans, const <double>[]), <double>[4, 4, 4]);
    expect(p.numbersAt(StorageKey.modelYSpans, const <double>[]), <double>[7]);
    expect(p.numberAt(StorageKey.modelFloors), 3);
    expect(p.numbersAt(StorageKey.modelStoreyHeights, const <double>[]).length, 3);
  });

  test('the bays are read from what the engineer types', () {
    expect(parseSpans('5, 5, 5'), <double>[5, 5, 5]);
    expect(parseSpans('5، 6'), <double>[5, 6]);
    expect(parseSpans('5 6'), <double>[5, 6]);
    expect(parseSpans('5, 0'), isNull, reason: 'a bay of zero is not a bay');
    expect(parseSpans(''), isNull);
    expect(parseSpans('خمسة'), isNull);
  });
}
