import 'dart:io';

import 'package:astruct/state/project_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the marker is read: the copy happens once, not on every launch', () async {
    // The marker was written after the copy loop and never consulted, so every
    // launch listed both folders and compared them - work that grew with every
    // project he saved, on the main isolate, on the path the launch waits on.
    final Directory root = await Directory.systemTemp.createTemp('mig');
    final Directory next = Directory('${root.path}/new')..createSync();
    final Directory legacy = Directory('${root.path}/old')..createSync();
    File('${legacy.path}/one.json').writeAsStringSync('{"a":1}');

    await openOrMigrate(next, legacy);
    expect(File('${next.path}/one.json').existsSync(), isTrue,
        reason: 'the first open carries the old project over');

    // A file added to the old folder after the marker exists must NOT be
    // carried over: that is what "already migrated" means.
    File('${legacy.path}/two.json').writeAsStringSync('{"b":2}');
    await openOrMigrate(next, legacy);
    expect(File('${next.path}/two.json').existsSync(), isFalse,
        reason: 'the marker was ignored and the old folder was read again');
  });

  test('a folder with no old projects still opens', () async {
    final Directory root = await Directory.systemTemp.createTemp('mig2');
    final Directory next = Directory('${root.path}/new')..createSync();
    await openOrMigrate(next, Directory('${root.path}/none'));
    expect(next.existsSync(), isTrue);
  });
}
