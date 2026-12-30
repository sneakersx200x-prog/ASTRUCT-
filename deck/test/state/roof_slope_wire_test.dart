// The wire, walked the way the app walks it.
//
// Every test of the slope built a BuildingModel by hand and handed it the slope
// itself, so the one thing nobody tried was the path a screen takes: a project
// in AppState, AppState.model, the wind reading what comes out. The slope was
// stored and read by nobody for exactly that reason.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

Project _project({double? roofTanSlope}) {
  final Project p = Project(name: 'Villa');
  p.put(StorageKey.modelFloors, 1);
  p.put(StorageKey.modelXSpans, <double>[5, 5]);
  p.put(StorageKey.modelYSpans, <double>[5]);
  p.put(StorageKey.modelStoreyHeights, <double>[3]);
  p.put(StorageKey.modelColumnSideM, 0.3);
  p.put(StorageKey.modelBeamWidthM, 0.25);
  p.put(StorageKey.modelSlabThicknessM, 0.14);
  if (roofTanSlope != null) {
    p.put(StorageKey.modelRoofTanSlope, roofTanSlope);
  }
  return p;
}

void main() {
  test('the slope the project holds reaches the model AppState builds', () {
    final AppState app = AppState();
    addTearDown(app.dispose);
    app.openProject(_project(roofTanSlope: 0.25));
    expect(app.model, isNotNull);
    expect(app.model!.roofTanSlope, 0.25);
  });

  test('a project with no slope says null, not zero', () {
    final AppState app = AppState();
    addTearDown(app.dispose);
    app.openProject(_project());
    expect(app.model, isNotNull);
    expect(app.model!.roofTanSlope, isNull);
    expect(app.model!.roofSlopeDegrees, isNull);
  });
}
