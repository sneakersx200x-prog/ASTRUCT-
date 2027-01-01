// The store's own rules, on a folder in /tmp: a save is a result, a project
// that fails to save says so, and a project that is opened is the whole file.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

/// A file layer that refuses to write, the way a phone with a full disk or a
/// folder the app cannot reach does.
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
    dir = await Directory.systemTemp.createTemp('astruct-store-test');
    files = IoProjectFiles(dir);
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('a created project is on the phone before it is returned', () async {
    final store = ProjectStore(files: files);
    final (Project p, SaveResult saved) = await store.create('فيلا ٠٤');

    expect(saved.ok, isTrue, reason: saved.failure?.toString());
    expect(saved.at, isNotNull);
    expect(await files.exists('${p.id}.json'), isTrue);

    final List<Project> listed = await store.list();
    expect(listed.length, 1);
    expect(listed.single.name, 'فيلا ٠٤');
    expect(listed.single.id, p.id);
    // The stair's landing support is a value the project starts with, shown on
    // the stair page and changeable there: a stair designed on a support he
    // never saw is another building's stair, so it is his project's value and
    // not a default buried in the engine.
    expect(p.modules['stair']?['landingSupport'], 'beam');
  });

  test('a value written is a value read back, by a store that never saw it',
      () async {
    final first = ProjectStore(files: files);
    final (Project p, _) = await first.create('Villa');
    p.setValue('model', 'xSpans', <double>[4, 4, 4]);
    p.setValue('model', 'ySpans', <double>[5, 5, 5]);
    p.setValue('model', 'floors', 3);
    expect((await first.save(p)).ok, isTrue);

    // A second store over the same folder: the file is the only thing the two
    // have in common, which is the point.
    final second = ProjectStore(files: files);
    final Project reopened = await second.read('${p.id}.json');
    expect(reopened.numbers('model', 'xSpans', const <double>[]), <double>[4, 4, 4]);
    expect(reopened.numbers('model', 'ySpans', const <double>[]), <double>[5, 5, 5]);
    expect(reopened.number('model', 'floors', 0), 3);
  });

  test('a save that fails says which step and where, and is not silent',
      () async {
    final store = ProjectStore(files: _RefusingFiles(files));
    final (Project p, SaveResult created) = await store.create('Villa');

    expect(created.ok, isFalse);
    expect(created.failure!.step, contains('Villa'));
    expect(created.failure!.cause, contains('no space'));
    // The screen's sentence names the cause in the reader's language; the
    // platform's words are kept for the details line.
    useLanguageForSession('ar');
    expect(created.sentence(), contains('مساحة'));
    clearLanguageOverride();
    expect(created.sentence(), contains('space'));
    expect(created.failure!.details(), contains('no space left on device'));
    expect(created.failure!.kind, StorageCause.noSpace);
    expect(store.lastFailure, isNotNull);

    // The project is still in hand - the caller decides what to do with a
    // project the phone did not keep - but nothing was written.
    expect(p.name, 'Villa');
    expect(await files.names(), isEmpty);
  });

  test('a file that will not parse is named, and does not take the list down',
      () async {
    final store = ProjectStore(files: files);
    final (Project good, _) = await store.create('Good');
    await files.write('broken.json', '{not json');

    final List<Project> listed = await store.list();
    expect(listed.map((Project p) => p.id), contains(good.id));
    expect(store.lastFailure, isNotNull);
    expect(store.lastFailure!.step, contains('broken.json'));
  });

  test('a rename moves the label, not the file', () async {
    final store = ProjectStore(files: files);
    final (Project p, _) = await store.create('Old');
    final (Project renamed, SaveResult saved) = await store.rename(p, 'New');

    expect(saved.ok, isTrue);
    expect(renamed.id, p.id);
    expect(await files.exists('${p.id}.json'), isTrue);
    expect((await store.read('${p.id}.json')).name, 'New');
  });

  _classificationTests();

  test('a delete removes the file and closes it if it was open', () async {
    final store = ProjectStore(files: files);
    final (Project p, _) = await store.create('Villa');
    expect(store.active?.id, p.id);

    expect(await store.delete(p), isTrue);
    expect(await files.exists('${p.id}.json'), isFalse);
    expect(store.active, isNull);
    expect(await store.list(), isEmpty);
  });
}

// The causes a person can act on, recognised from the platform's words and, for
// the ones whose platform text is the same sentence - a read, a delete, a failed
// rename - from the step the app itself wrote.
void _classificationTests() {
  test('a failure is classified by what it says', () {
    expect(
      const StorageFailure('save', '/x', 'FileSystemException: no space left on device').kind,
      StorageCause.noSpace,
    );
    expect(
      const StorageFailure('write', '/x', 'FileSystemException: Permission denied').kind,
      StorageCause.noPermission,
    );
    expect(
      const StorageFailure('read', '/x', 'FileSystemException: No such file or directory').kind,
      StorageCause.pathMissing,
    );
    // A save whose platform text matches none of the three named causes is a
    // save the platform refused: it is still a save, and the sentence still
    // says what the app was doing. Unknown is now the last door, for a step the
    // app did not write either.
    expect(
      const StorageFailure('save', '/x', 'something else entirely').kind,
      StorageCause.writeRefused,
    );
    expect(
      const StorageFailure('something new', '/x', 'something else entirely').kind,
      StorageCause.unknown,
    );
  });
}
