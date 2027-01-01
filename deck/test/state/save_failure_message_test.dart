// What a failed storage step says, and the number that stops a save for good.
//
// A walk over the app on 1 January 2027 found two screens printing "the save
// did not complete" and a third telling the reader his member was not kept.
// That one sentence covered eleven different failures, and three of them were
// not saves at all: a project that could not be read, a file that could not be
// deleted, and a refusal with no save in it all printed it. The reader was told
// his work was not being kept when the truth was that it could not be reached.
//
// These tests hold each cause to its own sentence, hold the refusal of a number
// JSON cannot carry, and hold the promise that one bad field does not stop the
// rest of the page.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

void main() {
  test('a save with no project open says so', () {
    const StorageFailure f =
        StorageFailure('save', '(no folder)', 'no project is open');
    expect(f.kind, StorageCause.noProject);
    expect(f.headline(), isNot(contains('did not complete')));
  });

  test('a number that is not finite is its own cause, and the sentence names the field', () {
    const StorageFailure f = StorageFailure(
      'save Villa: slab.fcu',
      '/projects',
      'the number in slab.fcu is not finite',
    );
    expect(f.kind, StorageCause.badNumber);
    expect(f.headline(), contains('slab.fcu'));
  });

  test('a refusal with no name is a refusal, not a failed save', () {
    const StorageFailure f =
        StorageFailure('rename', 'villa.json', 'the name is empty');
    expect(f.kind, StorageCause.emptyName);
    expect(f.headline(), isNot(contains('did not complete')));
  });

  test('no folder the app can write to is a device failure, not a save failure', () {
    const StorageFailure find = StorageFailure(
        'find a folder the app can write to', '(documents)', 'no plugin');
    expect(find.kind, StorageCause.noFolder);
    const StorageFailure open =
        StorageFailure('open the projects folder', '/p', 'FileSystemException');
    expect(open.kind, StorageCause.noFolder);
    expect(find.headline(), isNot(contains('did not complete')));
  });

  test('a project that cannot be read does not say the save failed', () {
    const StorageFailure f =
        StorageFailure('read Villa', '/p', 'FormatException: bad json');
    expect(f.kind, StorageCause.corruptFile);
    // The sentence the reader gets is about reading, because reading is what
    // failed: "the save did not complete" would send him to the wrong problem.
    expect(f.headline(), isNot(contains('did not complete')));
  });

  test('a delete that fails says delete', () {
    const StorageFailure f =
        StorageFailure('delete Villa', '/p', 'FileSystemException: locked');
    expect(f.kind, StorageCause.deleteFailed);
    expect(f.headline(), isNot(contains('did not complete')));
  });

  test('a save the platform refused is named, and still says what it was doing', () {
    const StorageFailure f =
        StorageFailure('save Villa', '/p', 'FileSystemException: rename failed');
    expect(f.kind, StorageCause.writeRefused);
    expect(f.headline(), contains('Villa'));
  });

  test('what nothing classified says the step, the place and the reason', () {
    const StorageFailure f = StorageFailure('something new', '/p', 'boom');
    expect(f.kind, StorageCause.unknown);
    expect(f.headline(), contains('something new'));
    expect(f.headline(), contains('boom'));
  });

  test('a NaN in the project is found and named by module and key', () {
    final Project p = Project(name: 'P');
    expect(p.firstNonFiniteValue(), isNull);
    p.setValue('slab', 'fcu', double.nan);
    expect(p.firstNonFiniteValue(), 'slab.fcu');
  });

  test('an infinity inside a list is found too', () {
    final Project p = Project(name: 'P');
    p.setValue('model', 'xSpans', <double>[5, double.infinity]);
    expect(p.firstNonFiniteValue(), 'model.xSpans[1]');
  });

  test('the store refuses to write a project holding a NaN, names the field, and leaves no file',
      () async {
    final Directory dir = Directory.systemTemp.createTempSync('astruct-save-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final Project p = Project(name: 'Villa');
    p.setValue('slab', 'fcu', double.infinity);
    final SaveResult r = await store.save(p);
    expect(r.ok, isFalse);
    expect(r.failure!.kind, StorageCause.badNumber);
    expect(r.failure!.headline(), contains('slab.fcu'));
    final List<String> written = <String>[
      for (final FileSystemEntity e in dir.listSync())
        if (e.path.endsWith('.json')) e.path,
    ];
    expect(written, isEmpty,
        reason: 'a refused save must not leave half a file behind');
  });

  test('a NaN is refused at the field, and never enters the project', () async {
    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    final Project p = Project(name: 'Villa');
    state.openProject(p);

    final SaveResult r = await state.writeValue('slab', 'fcu', double.nan);
    expect(r.ok, isFalse);
    expect(r.failure!.kind, StorageCause.badNumber);
    expect(r.failure!.headline(), contains('slab.fcu'));
    expect(p.maybeNumber('slab', 'fcu'), isNull);
    expect(p.firstNonFiniteValue(), isNull);

    await state.writeValue('slab', 'fy', 420);
    expect(p.maybeNumber('slab', 'fy'), 420);
    expect(p.firstNonFiniteValue(), isNull);
  });

  // The four below go through the real construction sites rather than building
  // a StorageFailure by hand: a cause that is defined and never returned is the
  // defect this file exists to catch, and a hand-built failure cannot catch it.
  test('both shapes of the no-folder failure are read as noFolder', () {
    // These are the two steps the app actually writes for this failure, taken
    // from project_files.dart:203 and :215. The first version of this file
    // matched the cause for the first one, which is the joined attempts and not
    // that sentence at all, so noFolder was defined, given a sentence and never
    // returned. This is the test that failed and the reason it exists.
    const StorageFailure find = StorageFailure(
      'find a folder the app can write to',
      '(documents, support, temporary)',
      'MissingPluginException(no implementation found)',
    );
    expect(find.kind, StorageCause.noFolder);
    const StorageFailure open = StorageFailure(
      'open the projects folder',
      '/data/app/projects',
      'FileSystemException: Cannot create file',
    );
    expect(open.kind, StorageCause.noFolder);
    expect(find.headline(), isNot(contains('did not complete')));
  });

  test('a write the platform refuses for an unclassified reason is writeRefused', () async {
    final Directory dir = Directory.systemTemp.createTempSync('astruct-refused-');
    addTearDown(() => dir.deleteSync(recursive: true));
    // A file where the projects folder should be: the write cannot land, and
    // the platform's words are none of the three named causes.
    final File blocker = File('${dir.path}/projects')..writeAsStringSync('x');
    final ProjectStore store =
        ProjectStore(files: IoProjectFiles(Directory(blocker.path)));
    final SaveResult r = await store.save(Project(name: 'Villa'));
    expect(r.ok, isFalse);
    expect(r.failure!.kind, StorageCause.writeRefused);
    expect(r.failure!.headline(), contains('Villa'));
  });

  test('a file that will not parse is read as corruptFile', () async {
    final Directory dir = Directory.systemTemp.createTempSync('astruct-corrupt-');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/villa.json').writeAsStringSync('{not json');
    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    await expectLater(
      store.read('villa.json'),
      throwsA(isA<StorageFailure>().having(
          (StorageFailure f) => f.kind, 'kind', StorageCause.corruptFile)),
    );
  });

  test('a rename with no name is a refusal, not a failed save', () async {
    final Directory dir = Directory.systemTemp.createTempSync('astruct-rename-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final Project p = Project(name: 'Villa');
    final (Project _, SaveResult r) = await store.rename(p, '   ');
    expect(r.ok, isFalse);
    expect(r.failure!.kind, StorageCause.emptyName);
  });

  test('a save with no project open reports noProject, not unknown', () async {
    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    final SaveResult r = await state.saveProject();
    expect(r.ok, isFalse);
    expect(r.failure!.kind, StorageCause.noProject);
    expect(r.failure!.headline(), isNot(contains('did not complete')));
  });
}
