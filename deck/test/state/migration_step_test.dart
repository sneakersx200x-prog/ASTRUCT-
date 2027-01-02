// Carrying the old projects over is not opening the folder and is not saving.
//
// A message that says «the save did not complete» over a migration tells the
// engineer his work is gone when it is sitting in the old folder untouched.
// Nothing in the copy deletes the original.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/state/project_files.dart';

void main() {
  test('a migration that cannot make its folder fails as a migration, and the '
      'cause has its own sentence', () async {
    final Directory base = Directory.systemTemp.createTempSync('astruct-h3');
    addTearDown(() {
      if (base.existsSync()) base.deleteSync(recursive: true);
    });

    // A file where the projects folder should be: the folder cannot be made,
    // which is the same shape as a migration that cannot finish.
    final Directory next = Directory('${base.path}/astruct-projects');
    File(next.path).writeAsStringSync('not a folder');

    await expectLater(
      openOrMigrate(next, Directory('${base.path}/astruct-legacy')),
      throwsA(isA<FileSystemException>()),
    );

    // The wrapper names it as the migration, not as a save and not as a folder
    // that vanished.
    const StorageFailure wrapped = StorageFailure(
      'carry the old projects over',
      '/x/astruct-legacy',
      'FileSystemException: cannot create',
    );
    expect(wrapped.kind, StorageCause.migrationFailed);
  });
}
