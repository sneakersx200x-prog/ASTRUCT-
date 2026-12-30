// The app state's project rules: opening loads the model, a project with no
// geometry has no model, and a failed save is visible to the screen.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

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
    made.put(StorageKey.modelXSpans, <double>[4, 4, 4]);
    made.put(StorageKey.modelYSpans, <double>[5, 5]);
    made.put(StorageKey.modelFloors, 3);
    made.put(StorageKey.modelStoreyHeights, <double>[3.5, 3.0, 3.0]);
    made.put(StorageKey.modelColumnSideM, 0.50);
    made.put(StorageKey.modelBeamWidthM, 0.25);
    made.put(StorageKey.modelSlabThicknessM, 0.16);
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

  test('a slab thickness the form offered is not a thickness he entered',
      () async {
    // The new-project form opens the field on 0.14. A project created without
    // touching it carries no thickness: the number on screen was a suggestion,
    // and a design built on a suggestion is a design nobody asked for.
    final app = AppState(store: ProjectStore(files: files));
    final (Project p, _) = await app.createProject(
      'Villa 06',
      xSpans: <double>[4, 4],
      ySpans: <double>[5, 5],
      floors: 3,
      storeyHeightM: 3.0,
      columnSideM: 0.50,
      beamWidthM: 0.25,
    );
    expect(p.numberAt(StorageKey.modelSlabThicknessM), isNull,
        reason: 'the form offers 0.14 and saves nothing when it is untouched');
    app.openProject(p);
    expect(app.model, isNull,
        reason: 'no thickness was entered, so the building is not built on one');
    expect(app.modelGaps, contains('slabThicknessM'));
  });

  test('a slab thickness he typed is the one the model carries', () async {
    final app = AppState(store: ProjectStore(files: files));
    final (Project p, _) = await app.createProject(
      'Villa 07',
      xSpans: <double>[4, 4],
      ySpans: <double>[5, 5],
      floors: 3,
      storeyHeightM: 3.0,
      columnSideM: 0.50,
      beamWidthM: 0.25,
      slabThicknessM: 0.18,
    );
    expect(p.numberAt(StorageKey.modelSlabThicknessM), 0.18);
    app.openProject(p);
    expect(app.model!.slabThicknessM, 0.18);
    expect(app.modelGaps, isNot(contains('slabThicknessM')));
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
        await app.put(StorageKey.modelXSpans, <double>[6, 6]);
    expect(saved.ok, isTrue);

    final Project reopened = await ProjectStore(files: files).read('${p.id}.json');
    expect(reopened.numbersAt(StorageKey.modelXSpans, const <double>[]), <double>[6, 6]);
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
    made.put(StorageKey.modelXSpans, <double>[4, 4, 4]);
    made.put(StorageKey.modelYSpans, <double>[5, 5]);
    expect((await writer.saveProject()).ok, isTrue);

    expect(writer.modelGaps, contains('storeyHeights'));
    expect(writer.modelGaps, contains('columnSideM'));
    expect(writer.modelGaps, contains('slabThicknessM'));
    expect(writer.model, isNull);
    expect(made.numbersAt(StorageKey.modelStoreyHeights, const <double>[]), isEmpty);
    expect(made.modules['model'].toString().contains('3.1'), isFalse);
  });

  test('a project survives a restart: closed app, new state, same building',
      () async {
    // The scenario the user reports: create a project, close the app, open it
    // again. Nothing of the first AppState is reused here - the second one is
    // built from the folder, which is what a restart is.
    final writer = AppState(store: ProjectStore(files: IoProjectFiles(dir)));
    final (Project made, SaveResult first) =
        await writer.createProject('Villa restart');
    expect(first.ok, isTrue);
    made.put(StorageKey.modelXSpans, <double>[4, 4, 4]);
    made.put(StorageKey.modelYSpans, <double>[5, 5]);
    made.put(StorageKey.modelFloors, 3);
    made.put(StorageKey.modelStoreyHeights, <double>[3.5, 3.0, 3.0]);
    made.put(StorageKey.modelColumnSideM, 0.45);
    made.put(StorageKey.modelBeamWidthM, 0.30);
    made.put(StorageKey.modelSlabThicknessM, 0.16);
    made.put(StorageKey.slabFcu, 35.0);
    made.put(StorageKey.slabFy, 420.0);
    made.put(StorageKey.slabBarDia, 16.0);
    expect((await writer.saveProject()).ok, isTrue);

    // The restart: a new store over the same folder, and a state that has never
    // seen the first one.
    final reader = AppState(store: ProjectStore(files: IoProjectFiles(dir)));
    final List<Project> listed = await reader.store.list();
    expect(listed.map((Project p) => p.id), contains(made.id));
    final Project reopened = await reader.store.read('${made.id}.json');
    reader.openProject(reopened);

    final model = reader.model;
    expect(model, isNotNull, reason: 'the building has to come back');
    expect(model!.xSpans, <double>[4, 4, 4]);
    expect(model.ySpans, <double>[5, 5]);
    expect(model.floors, 3);
    expect(model.storeyHeights, <double>[3.5, 3.0, 3.0]);
    expect(model.columnSideM, 0.45);
    expect(model.beamWidthM, 0.30);
    expect(model.slabThicknessM, 0.16);
    // The materials the engines read, from the same file.
    final m = materialsReadiness(ProjectInputs(project: reopened));
    expect(m.fcu, 35);
    expect(m.fy, 420);
    expect(m.barDiaMm, 16);
  });
}
