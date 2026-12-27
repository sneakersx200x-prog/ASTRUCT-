// The app state's project rules: opening loads the model, a project with no
// geometry has no model, and a failed save is visible to the screen.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

class _RefusingFiles implements ProjectFiles {
  _RefusingFiles(this.inner);

  final ProjectFiles inner;

  @override
  String get path => inner.path;

  @override
  Future<void> delete(String name) => inner.delete(name);

  @override
  Future<bool> exists(String name) => inner.exists(name);

  @override
  Future<List<String>> names() => inner.names();

  @override
  Future<String> read(String name) => inner.read(name);

  @override
  Future<void> write(String name, String contents) async {
    throw const FileSystemException('no space left on device');
  }
}

void main() {
  late Directory dir;
  late IoProjectFiles files;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('astruct-state-test');
    files = IoProjectFiles(dir);
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('opening a project loads the whole model, not its name', () async {
    // Written by one state, read by another that shares only the folder.
    final writer = AppState(store: ProjectStore(files: files));
    final (Project made, _) = await writer.createProject('Villa 04');
    made.setValue('model', 'xSpans', <double>[4, 4, 4]);
    made.setValue('model', 'ySpans', <double>[5, 5]);
    made.setValue('model', 'floors', 3);
    made.setValue('model', 'storeyHeights', <double>[3.5, 3.0, 3.0]);
    made.setValue('model', 'columnSideM', 0.50);
    made.setValue('model', 'beamWidthM', 0.25);
    made.setValue('model', 'slabThicknessM', 0.16);
    // The loads are inputs of the building: a project with geometry and no
    // loads has no model to design on, so this fixture carries them.
    made.setValue('loads', 'gConc', 25);
    made.setValue('loads', 'finishes', 1.5);
    made.setValue('loads', 'plaster', 0.5);
    made.setValue('loads', 'partitions', 1.0);
    made.setValue('loads', 'extra', 0.5);
    made.setValue('loads', 'roofFinishes', 2.0);
    made.setValue('loads', 'live', 2.0);
    made.setValue('loads', 'roofLive', 1.5);
    made.setValue('wall', 'brick', 'red_25x12x6');
    made.setValue('wall', 'thicknessMm', 250.0);
    made.setValue('wall', 'plasterMm', 20.0);
    expect((await writer.saveProject()).ok, isTrue);

    final reader = AppState(store: ProjectStore(files: files));
    expect(reader.project, isNull);
    expect(reader.model, isNull, reason: 'no project open, no building');

    final Project opened = await reader.store.read('${made.id}.json');
    reader.openProject(opened);

    expect(reader.project!.id, made.id);
    expect(reader.store.active!.id, made.id);
    final model = reader.model!;
    expect(model.xSpans, <double>[4, 4, 4]);
    expect(model.ySpans, <double>[5, 5]);
    expect(model.floors, 3);
    expect(model.slabThicknessM, 0.16);
  });

  test('a project with no geometry has no model, not a default building',
      () async {
    final app = AppState(store: ProjectStore(files: files));
    final (Project p, _) = await app.createProject('Empty');
    app.openProject(p);

    expect(app.project, isNotNull);
    expect(app.model, isNull, reason: 'nothing was entered, so there is no building');
  });

  test('a save that fails reaches the screen, with the step and the reason',
      () async {
    final app = AppState(store: ProjectStore(files: _RefusingFiles(files)));
    final (_, SaveResult created) = await app.createProject('Villa');

    expect(created.ok, isFalse);
    expect(app.lastSave!.ok, isFalse);
    expect(app.storageError, isNotNull);
    expect(app.storageError!.cause, contains('no space'));
    expect(app.lastSave!.sentence(), contains('space'));
    useLanguageForSession('ar');
    expect(app.lastSave!.sentence(), contains('مساحة'));
    clearLanguageOverride();
  });

  test('a value typed is a value the file holds', () async {
    final app = AppState(store: ProjectStore(files: files));
    final (Project p, _) = await app.createProject('Villa');
    app.openProject(p);

    final SaveResult saved =
        await app.writeValue('model', 'xSpans', <double>[6, 6]);
    expect(saved.ok, isTrue);

    final Project reopened = await ProjectStore(files: files).read('${p.id}.json');
    expect(reopened.numbers('model', 'xSpans', const <double>[]), <double>[6, 6]);
  });

  test('saving with no project open is a failure that says so, not a crash',
      () async {
    final app = AppState(store: ProjectStore(files: files));
    final SaveResult r = await app.saveProject();
    expect(r.ok, isFalse);
    expect(r.failure!.cause, contains('no project'));
  });

  test('no storey heights, no model - and no height invented in its place', () async {
    // The design follows the storey height: a wall load rides on it. A project
    // that never held one must not be designed on 3.1 m, and the state must say
    // which input it is waiting for rather than hand out a building.
    final writer = AppState(store: ProjectStore(files: files));
    final (Project made, _) = await writer.createProject('Villa 05');
    made.setValue('model', 'xSpans', <double>[4, 4, 4]);
    made.setValue('model', 'ySpans', <double>[5, 5]);
    expect((await writer.saveProject()).ok, isTrue);

    expect(writer.modelGaps, contains('storeyHeights'));
    expect(writer.modelGaps, contains('columnSideM'));
    expect(writer.modelGaps, contains('slabThicknessM'));
    expect(writer.model, isNull);
    expect(made.numbers('model', 'storeyHeights', const <double>[]), isEmpty);
    expect(made.modules['model'].toString().contains('3.1'), isFalse);
  });
  test('a project with geometry and no loads has no model, and names the key', () {
    final Project p = Project(name: 'no loads');
    p.setValue('model', 'xSpans', <double>[4, 4, 4]);
    p.setValue('model', 'ySpans', <double>[5, 5]);
    p.setValue('model', 'floors', 3);
    p.setValue('model', 'storeyHeights', <double>[3.5, 3.0, 3.0]);
    p.setValue('model', 'columnSideM', 0.50);
    p.setValue('model', 'beamWidthM', 0.25);
    p.setValue('model', 'slabThicknessM', 0.16);
    final AppState state = AppState();
    state.openProject(p);
    // Every dimension is there and the building still cannot be designed: a
    // model on the workbook's 2.00 kN/m2 is a building nobody described.
    expect(state.model, isNull);
    expect(state.modelGaps, contains('loads.live'));
    expect(state.modelGaps, contains('loads.finishes'));
  });

  test('a project with its loads designs on them, not on the reference 2.00', () {
    final Project p = Project(name: 'with loads');
    p.setValue('model', 'xSpans', <double>[4, 4, 4]);
    p.setValue('model', 'ySpans', <double>[5, 5]);
    p.setValue('model', 'floors', 3);
    p.setValue('model', 'storeyHeights', <double>[3.5, 3.0, 3.0]);
    p.setValue('model', 'columnSideM', 0.50);
    p.setValue('model', 'beamWidthM', 0.25);
    p.setValue('model', 'slabThicknessM', 0.16);
    p.setValue('loads', 'gConc', 25);
    p.setValue('loads', 'finishes', 1.5);
    p.setValue('loads', 'plaster', 0.5);
    p.setValue('loads', 'partitions', 1.0);
    p.setValue('loads', 'extra', 0.5);
    p.setValue('loads', 'roofFinishes', 2.0);
    // 3.00 and not the reference's 2.00: the design load has to carry the
    // number the engineer entered.
    p.setValue('loads', 'live', 3.0);
    p.setValue('loads', 'roofLive', 1.5);
    p.setValue('wall', 'brick', 'red_25x12x6');
    p.setValue('wall', 'thicknessMm', 250.0);
    p.setValue('wall', 'plasterMm', 20.0);
    final AppState state = AppState();
    state.openProject(p);
    expect(state.model, isNotNull);
    expect(state.model!.loads!.liveKnm2, 3.0);
  });

}
