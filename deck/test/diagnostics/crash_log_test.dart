import 'dart:io';

import 'package:astruct/diagnostics/crash_log.dart';
import 'package:flutter_test/flutter_test.dart';

/// The fault record: what it keeps, and what it costs when it cannot write.
///
/// He said "there are faults". A fault that closes the app leaves nothing
/// behind, and a `catch` that swallows one leaves a screen that says nothing -
/// both read as the app being broken with no way to say how. The rule that
/// matters most here is the last one: a log that fails must not become the
/// second failure.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('crash-log-test');
    CrashLog.overridePath = '${dir.path}/faults.txt';
    await CrashLog.clear();
  });

  tearDown(() async {
    CrashLog.overridePath = null;
    await CrashLog.clear();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('a fault is kept in memory and on disk, with the top of the stack',
      () async {
    CrashLog.record(
      StateError('the slab thickness was empty'),
      StackTrace.current,
      kind: 'build',
      where: 'slab screen',
    );
    await CrashLog.pending;

    expect(CrashLog.recent, hasLength(1));
    expect(CrashLog.recent.single.kind, 'build');
    expect(CrashLog.recent.single.where, 'slab screen');
    expect(CrashLog.recent.single.message, contains('slab thickness'));

    final List<String> lines = await CrashLog.read();
    expect(lines, hasLength(1));
    expect(lines.single, contains('build slab screen'));
    expect(lines.single, contains('@'));
  });

  test('the record is a trail, not a history', () async {
    for (var i = 0; i < CrashLog.keep + 5; i++) {
      CrashLog.record('fault $i', null, kind: 'caught');
    }
    await CrashLog.pending;
    expect(CrashLog.recent, hasLength(CrashLog.keep));
    expect(CrashLog.recent.first.message, contains('fault 5'));
    expect(CrashLog.recent.last.message, contains('fault ${CrashLog.keep + 4}'));
    expect(await CrashLog.read(), hasLength(CrashLog.keep));
  });

  test('a record that cannot be written costs the line, not the app',
      () async {
    CrashLog.overridePath = '${dir.path}/no-such-folder/faults.txt';
    expect(
      () => CrashLog.record(StateError('still counts'), null),
      returnsNormally,
    );
    await CrashLog.pending;
    expect(CrashLog.recent, hasLength(1));
  });

  test('his choice clears the file and the memory', () async {
    CrashLog.record('one', null);
    await CrashLog.pending;
    await CrashLog.clear();
    expect(CrashLog.recent, isEmpty);
    expect(await CrashLog.read(), isEmpty);
  });

  test('a very long failure is cut to its first line', () {
    CrashLog.record(
      'FormatException: ${'x' * 400}\nsecond line',
      null,
      kind: 'zone',
    );
    expect(CrashLog.recent.single.message.length, lessThanOrEqualTo(303));
    expect(CrashLog.recent.single.message, isNot(contains('second line')));
  });
}
