// The column sheets reach the document, and the set grows by them.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the set carries the columns', () async {
    final Directory dir = Directory('/tmp/set-projects')
      ..createSync(recursive: true);
    final Project p = Project(name: 'column set');
    p.put(StorageKey.modelXSpans, <double>[5, 5, 5]);
    p.put(StorageKey.modelYSpans, <double>[6, 6]);
    p.put(StorageKey.modelFloors, 5);
    p.put(StorageKey.modelStoreyHeightM, 3.1);
    p.put(StorageKey.modelStoreyHeights, <double>[3.1, 3.1, 3.1, 3.1, 3.1]);
    p.put(StorageKey.modelColumnSideM, 0.5);
    p.put(StorageKey.modelBeamWidthM, 0.25);
    p.put(StorageKey.modelSlabThicknessM, 0.14);
    p.put(StorageKey.modelColumnEndCase, 2.0);
    for (final MapEntry<String, double> v in <String, double>{
      'gConc': 25, 'finishes': 1.5, 'plaster': 0.5, 'partitions': 1.0,
      'extra': 0.5, 'roofFinishes': 1.5, 'live': 2.0, 'roofLive': 1.5,
    }.entries) {
      p.put(StorageKey.of('loads', v.key)!,  v.value);
    }
    p.put(StorageKey.slabFcu, 30.0);
    p.put(StorageKey.slabFy, 420.0);

    final AppState state = AppState(
      store: ProjectStore(files: IoProjectFiles(dir)),
    );
    await state.createProject(
      'column set',
      xSpans: <double>[5, 5, 5],
      ySpans: <double>[6, 6],
      floors: 5,
      storeyHeightM: 3.1,
      columnSideM: 0.5,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
    );
    final Project project = state.project!;
    project.put(StorageKey.modelColumnEndCase, 2.0);
    for (final MapEntry<String, double> v in <String, double>{
      'gConc': 25, 'finishes': 1.5, 'plaster': 0.5, 'partitions': 1.0,
      'extra': 0.5, 'roofFinishes': 1.5, 'live': 2.0, 'roofLive': 1.5,
    }.entries) {
      project.put(StorageKey.of('loads', v.key)!,  v.value);
    }
    project.put(StorageKey.slabFcu, 30.0);
    project.put(StorageKey.slabFy, 420.0);
    final BuildingModel model = state.model!;
    final ProjectReading reading = ProjectReading.read(project: p, model: model);
    final int active =
        reading.columns?.groups.where((g) => g.active).length ?? 0;
    print('SET groups=$active');

    final List<int> without = await ReportSet.build(project: project, lang: 'ar');
    final List<int> withColumns =
        await ReportSet.build(project: project, lang: 'ar', reading: reading);
    print('SET bytes without=${without.length} with=${withColumns.length}');
    expect(active, greaterThan(0));
    expect(withColumns.length, greaterThan(without.length));

    File('/tmp/column-set.pdf').writeAsBytesSync(withColumns);
    print('SET wrote /tmp/column-set.pdf');
  });
}
