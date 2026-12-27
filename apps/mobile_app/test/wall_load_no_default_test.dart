// A project that has not entered its walls has no walls in it.
//
// `wallLoadKNm` read `number('loads', 'wallKnm2', 11.024 / 2.96)` and the same
// for the height, so every project answered 11.024 kN/m whether or not anyone
// had said what its walls weigh. The chain, on the other hand, added nothing
// unless both halves were entered. Two answers to one question in one app: the
// model said there were walls, the chain said there were none.
//
// Now the model says null, and the chain says in words that no wall is entered
// rather than printing a zero that reads as "this building has no walls".

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/project_store.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('wall-test');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.project = AppState.instance.startProjectIfNone('walls');
  });

  tearDown(() async {
    AppState.instance.store.dispose();
    AppState.instance.project = null;
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('no wall entered is null, not the reference 11.024', () {
    expect(AppState.instance.project!.has('loads', 'wallKnm2'), isFalse);
    expect(AppState.instance.model.wallLoadKNm, isNull);

    final walls = AppState.instance.loadChain.stages.firstWhere(
      (s) => s.name == 'Walls',
    );
    expect(walls.perFloorKN, 0);
    expect(walls.source, contains('no wall is entered'));
  });

  test('a wall entered is its weight times its height', () {
    AppState.instance.touch('loads', 'wallKnm2', 3.72);
    AppState.instance.touch('loads', 'wallHeight', 2.96);

    expect(AppState.instance.model.wallLoadKNm, closeTo(11.0112, 1e-4));
    final walls = AppState.instance.loadChain.stages.firstWhere(
      (s) => s.name == 'Walls',
    );
    expect(walls.source, contains('the exterior lines only'));
    expect(walls.perFloorKN, greaterThan(0));
  });

  test('half a wall is no wall: the height alone carries nothing', () {
    AppState.instance.touch('loads', 'wallKnm2', 3.72);

    expect(AppState.instance.model.wallLoadKNm, isNull);
    final walls = AppState.instance.loadChain.stages.firstWhere(
      (s) => s.name == 'Walls',
    );
    expect(walls.perFloorKN, 0);
  });
}
