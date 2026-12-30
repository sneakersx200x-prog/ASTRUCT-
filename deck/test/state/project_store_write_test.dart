// What a save does when two of them meet, and what a failed save leaves behind.
//
// Each test here is one of the ways "the thickness reverts" and "a new project
// does nothing" were reached: a write that overlapped another and lost, a
// timestamp that moved without a file, and a folder that failed once and was
// never tried again.
import 'dart:io';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

/// A folder that holds one writer at a time, the way the phone's does.
///
/// One temp name per project means a second write that starts while the first
/// is still renaming finds the temp file gone and fails with PathNotFound.
class _OneWriterAtATime implements ProjectFiles {
  _OneWriterAtATime(this.dir);

  final Directory dir;
  bool _busy = false;
  int refusals = 0;
  int writes = 0;

  @override
  String get path => dir.path;

  @override
  Future<List<String>> names() async => <String>[
    for (final FileSystemEntity e in dir.listSync())
      if (e is File && e.path.endsWith('.json')) e.uri.pathSegments.last,
  ];

  @override
  Future<bool> exists(String name) => File('${dir.path}/$name').exists();

  @override
  Future<String> read(String name) => File('${dir.path}/$name').readAsString();

  @override
  Future<void> write(String name, String contents) async {
    if (_busy) {
      refusals++;
      throw FileSystemException('PathNotFoundException: rename', name);
    }
    _busy = true;
    try {
      // The wait a real write spends on the disk, so a second write has the
      // chance to arrive inside it.
      await Future<void>.delayed(Duration.zero);
      await File('${dir.path}/$name').writeAsString(contents, flush: true);
      writes++;
    } finally {
      _busy = false;
    }
  }

  @override
  Future<void> delete(String name) async {
    final File f = File('${dir.path}/$name');
    if (await f.exists()) await f.delete();
  }
}

/// A folder that refuses every write, with the platform's own words.
class _RefusingFiles implements ProjectFiles {
  _RefusingFiles(this.dir);

  final Directory dir;

  @override
  String get path => dir.path;

  @override
  Future<List<String>> names() async => <String>[];

  @override
  Future<bool> exists(String name) async => false;

  @override
  Future<String> read(String name) async => '';

  @override
  Future<void> write(String name, String contents) async =>
      throw FileSystemException('No space left on device', name);

  @override
  Future<void> delete(String name) async {}
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('astruct-write-');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('two saves of one project in one turn: both land, one at a time', () async {
    final _OneWriterAtATime files = _OneWriterAtATime(dir);
    final ProjectStore store = ProjectStore(files: files);
    final (Project p, SaveResult created) = await store.create('Villa');
    expect(created.ok, isTrue, reason: 'the project itself must save first');

    p.put(StorageKey.slabThickness, 250.0);
    final List<SaveResult> answers = await Future.wait(<Future<SaveResult>>[
      store.save(p),
      store.save(p),
      store.save(p),
    ]);

    expect(files.refusals, 0, reason: 'no write may meet another write');
    expect(answers.every((SaveResult r) => r.ok), isTrue);
    expect(files.writes, 4, reason: 'the create and the three saves');
  });

  test('a save that fails leaves the project where it was', () async {
    final ProjectStore store = ProjectStore(files: _RefusingFiles(dir));
    final Project p = Project(name: 'Villa', modified: DateTime(2026, 1, 1));
    final DateTime before = p.modified;

    final SaveResult answer = await store.save(p);

    expect(answer.ok, isFalse);
    expect(p.modified, before,
        reason: 'a file that was never written is not the newest edit');
    expect(store.lastFailure, isNotNull);
    expect(store.lastFailure!.kind, StorageCause.noSpace);
  });

  test('a folder that fails once is opened on the next call', () async {
    int calls = 0;
    final ProjectStore store = ProjectStore(opener: () async {
      calls++;
      if (calls == 1) {
        throw const StorageFailure(
            'find a folder the app can write to', '(documents)', 'no such file');
      }
      return IoProjectFiles(dir);
    });

    expect(await store.list(), isEmpty, reason: 'the first open fails');

    final (Project p, SaveResult saved) = await store.create('Villa');
    expect(saved.ok, isTrue, reason: 'the second open must be tried');
    expect(calls, 2);
    expect(await store.list(), hasLength(1));
    expect((await store.list()).single.name, p.name);
  });

  test('writes to one project that start together all land', () async {
    final IoProjectFiles files = IoProjectFiles(dir);

    await Future.wait(<Future<void>>[
      for (int i = 0; i < 8; i++) files.write('one.json', '{"n":$i}'),
    ]);

    expect(await File('${dir.path}/one.json').exists(), isTrue);
    expect(
      dir.listSync().where((FileSystemEntity e) => e.path.endsWith('.tmp')),
      isEmpty,
      reason: 'a temp file left behind is a write that did not finish',
    );
  });
}
