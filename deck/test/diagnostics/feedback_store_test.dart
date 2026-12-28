import 'dart:convert';

import 'package:astruct/app_version.dart';
import 'package:astruct/diagnostics/feedback_capture.dart';
import 'package:astruct/diagnostics/feedback_entry.dart';
import 'package:astruct/diagnostics/feedback_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// The defect reports: one file each, and a bad file that cannot hide the rest.
class _MemoryFiles implements FeedbackFiles {
  _MemoryFiles([Map<String, String>? files]) : files = files ?? <String, String>{};

  final Map<String, String> files;
  int writes = 0;
  bool failWrites = false;

  @override
  String get folderName => 'memory';

  @override
  Future<List<String>> names() async => files.keys.toList()..sort();

  @override
  Future<String?> read(String name) async => files[name];

  @override
  Future<void> write(String name, String data) async {
    writes++;
    if (failWrites) throw StateError('no room');
    files[name] = data;
  }

  @override
  Future<void> remove(String name) async {
    files.remove(name);
  }
}

FeedbackEntry _entry({String id = '1', String? note = 'the screen went blank'}) =>
    FeedbackEntry(
      id: id,
      at: DateTime.utc(2026, 12, 27, 10),
      screen: 'Slabs',
      subtitle: 'slab thickness',
      language: 'ar',
      theme: 'dark',
      version: '1.0.0',
      build: 41,
      commit: '',
      shown: <String>['Slab thickness', '140'],
      log: <String>['12:00:01 saving'],
      note: note,
      shot: null,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a report survives the round trip through its file', () async {
    final _MemoryFiles files = _MemoryFiles();
    final FeedbackStore store = FeedbackStore(files: files);
    await store.add(_entry());

    final List<FeedbackEntry> all = await store.all();
    expect(all, hasLength(1));
    expect(all.single.screen, 'Slabs');
    expect(all.single.note, 'the screen went blank');
    expect(all.single.shown, contains('140'));
    expect(all.single.build, 41);
  });

  test('one corrupt report does not hide the others', () async {
    final _MemoryFiles files = _MemoryFiles(<String, String>{
      'broken.json': 'not json at all',
    });
    final FeedbackStore store = FeedbackStore(files: files);
    await store.add(_entry(id: '2'));
    expect(await store.all(), hasLength(1));
  });

  test('reports come back newest first', () async {
    final _MemoryFiles files = _MemoryFiles();
    final FeedbackStore store = FeedbackStore(files: files);
    await store.add(_entry(id: 'old'));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await store.add(_entry(id: 'new'));
    final List<FeedbackEntry> all = await store.all();
    expect(all.first.id, 'new');
  });

  test('the picture is written under the name the report records', () async {
    final _MemoryFiles files = _MemoryFiles();
    final FeedbackStore store = FeedbackStore(files: files);
    final FeedbackEntry entry = _entry(id: '3');
    await store.add(
      FeedbackEntry(
        id: entry.id,
        at: entry.at,
        screen: entry.screen,
        subtitle: entry.subtitle,
        language: entry.language,
        theme: entry.theme,
        version: entry.version,
        build: entry.build,
        commit: entry.commit,
        shown: entry.shown,
        log: entry.log,
        note: entry.note,
        shot: 'shot-1.b64',
      ),
      shotBase64: 'aGVsbG8=',
    );
    expect(files.files['shot-1.b64'], 'aGVsbG8=');
    expect(await store.shotOf((await store.all()).single), 'aGVsbG8=');
  });

  test('a write that fails says so instead of reporting a saved report',
      () async {
    final _MemoryFiles files = _MemoryFiles()..failWrites = true;
    final FeedbackStore store = FeedbackStore(files: files);
    await expectLater(store.add(_entry()), throwsA(isA<StateError>()));
  });

  test('the batch export is one document a work list can be made from',
      () async {
    final String json = FeedbackEntry.batchJson(<FeedbackEntry>[_entry()]);
    final Map<String, dynamic> decoded =
        jsonDecode(json) as Map<String, dynamic>;
    expect(decoded['schema'], kFeedbackSchema);
    expect(decoded['count'], 1);
    expect((decoded['reports'] as List<dynamic>).single['screen'], 'Slabs');
  });

  test('a key in a log line never reaches a report', () {
    expect(
      redact('GET /x Authorization: Bearer abcdefghijklmnop'),
      contains('<redacted>'),
    );
    expect(redact('token ghp_${'a' * 40}'), isNot(contains('a' * 40)));
    // Short secrets: under the length rule, and still secrets.
    expect(redact('password=hunter2'), isNot(contains('hunter2')));
    expect(redact('https://x.test/a?api_key=abc123def&y=1'),
        isNot(contains('abc123def')));
    expect(redact('Authorization: Basic dXNlcjpwYXNzd29yZA=='),
        isNot(contains('dXNlcjpwYXNzd29yZA')));
    expect(redact('signingKey: 1234567890abcdef'), isNot(contains('1234567890abcdef')));
    // And the report keeps what it is for: a digest is not a secret.
    expect(redact('sha256 mismatch: 3f2a'), contains('3f2a'));
  });

  test('a capture carries the screen, the build and the log', () async {
    final FeedbackEntry entry = await captureReport(
      screen: 'Slabs',
      subtitle: 'slab thickness',
      language: 'ar',
      theme: 'dark',
      note: 'the thickness went back to 140',
    );
    // The build comes from the one constant the pubspec owns, so a release
    // bump does not break this test - and test/version_guard_test.dart is what
    // keeps that constant equal to the pubspec.
    expect(entry.version, kAppVersion);
    expect(entry.build, kAppBuild);
    expect(entry.language, 'ar');
    expect(entry.note, 'the thickness went back to 140');
  });
}
