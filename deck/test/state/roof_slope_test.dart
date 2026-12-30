// The roof's slope is one input with two readers: the wind's roof coefficient
// and table (4-1)'s roof row. It lives in `model` because it is geometry, and a
// project that does not hold it has no slope - not a flat roof.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/loads/live_load_table.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('astruct-roof-slope');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  AppState _app() => AppState(
    store: ProjectStore(files: IoProjectFiles(dir)),
    webFonts: false,
  );

  test('the key is model.roofTanSlope, and no slope is null', () {
    final AppState app = _app();
    final Project p = Project(name: 'Villa');
    app.openProject(p);
    expect(app.roofTanSlope, isNull, reason: 'nothing entered, no slope');

    p.put(StorageKey.modelRoofTanSlope, 0.35);
    expect(app.roofTanSlope, 0.35);
  });

  test('the slope picks the roof row, and null picks none', () {
    final AppState app = _app();
    final Project p = Project(name: 'Villa');
    app.openProject(p);

    // No slope: no row. The screen says which input it is waiting for.
    expect(
      LiveLoadTable.roofRow(
        tanSlope: app.roofTanSlope,
        accessible: false,
        rigid: false,
      ),
      isNull,
    );

    p.put(StorageKey.modelRoofTanSlope, 0.9);
    expect(
      LiveLoadTable.roofRow(
        tanSlope: app.roofTanSlope,
        accessible: false,
        rigid: false,
      )!.id,
      'roof.sloped.over06.unreachable.flexible',
    );
  });
}
