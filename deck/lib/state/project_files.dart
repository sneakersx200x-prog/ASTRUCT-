// The project's files on the phone: where they are, how they are read, and
// what happens when a step fails.
//
// The old app's worst defects lived here, and all of them were the same shape:
// a write that failed and said nothing, so a screen showed a value that was
// never kept, and he typed it again and again - "new project does nothing",
// "the thickness reverts". A failure is therefore a value that travels back to
// the caller with the step, the path and the platform's own words, never a
// swallowed exception and never a silent fallback to memory.
//
// The file layer is separate from the store on purpose: a test drives the store
// against a folder in /tmp, and the app drives it against the documents folder
// the platform gives it.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:path_provider/path_provider.dart';

import '../engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';

/// The classes of storage failure a person can act on. Anything else is
/// "the save did not complete", which is the truth without the jargon.
enum StorageCause {
  noSpace,
  noPermission,
  pathMissing,
  noProject,
  badNumber,
  emptyName,
  noFolder,
  corruptFile,
  writeRefused,
  deleteFailed,
  migrationFailed,
  unknown,
}

/// A storage step that failed, named so the screen can say where it happened
/// instead of swallowing it. The path is the one the app tried, on the phone.
class StorageFailure implements Exception {
  const StorageFailure(this.step, this.path, this.cause);

  /// What the app was doing: "read the projects folder", "save Villa 04".
  final String step;

  /// The folder or file it tried, so the message names a place.
  final String path;

  /// The platform's own words, or the app's, kept verbatim.
  final String cause;

  @override
  String toString() => 'StorageFailure($step): $path: $cause';

  /// What went wrong, in the few classes a person can act on. The technical
  /// text is kept for whoever fixes it; this is the part a screen prints.
  StorageCause get kind {
    final String c = cause.toLowerCase();
    if (c.contains('no space') || c.contains('enospc') || c.contains('disk full')) {
      return StorageCause.noSpace;
    }
    if (c.contains('permission') || c.contains('denied') ||
        c.contains('eacces') || c.contains('operation not permitted')) {
      return StorageCause.noPermission;
    }
    if (c.contains('no such file') || c.contains('enoent') ||
        c.contains('not exist') || c.contains('cannot find')) {
      return StorageCause.pathMissing;
    }
    if (c.contains('no project is open')) return StorageCause.noProject;
    // jsonEncode throws on NaN and on infinity, and the store names the field
    // before it gets that far.
    if (c.contains('is not finite') ||
        c.contains('encodable object') ||
        c.contains('jsonunsupported')) {
      return StorageCause.badNumber;
    }
    if (c.contains('the name is empty')) return StorageCause.emptyName;
    // The rest are told apart by the step, because the platform's text for them
    // is the same kind of sentence - "FileSystemException: ..." - and the step
    // is the part the app itself wrote.
    //
    // The step, and not the cause: 'find a folder the app can write to' is the
    // step of the failure that has no folder, while its cause is the joined
    // attempts. Reading the cause for that sentence matched nothing, so noFolder
    // was defined, given a sentence and never returned - a cause in the enum and
    // not in the path. The test below caught it.
    if (step.startsWith('find a folder the app can write to')) {
      return StorageCause.noFolder;
    }
    if (step.startsWith('open the projects folder')) {
      return StorageCause.noFolder;
    }
    if (step.startsWith('carry the old projects over')) {
      return StorageCause.migrationFailed;
    }
    if (step.startsWith('read ')) return StorageCause.corruptFile;
    if (step.startsWith('delete ')) return StorageCause.deleteFailed;
    if (step.startsWith('save')) return StorageCause.writeRefused;
    return StorageCause.unknown;
  }

  /// The sentence a screen prints: what happened and what to do about it, in
  /// the reader's language, from the key table.
  /// The sentence a screen prints, chosen by the cause.
  ///
  /// It used to be one sentence for everything: "the save did not complete".
  /// A read that failed, a delete that failed and a refusal with no save in it
  /// all printed that, which told the reader his work was not being kept when
  /// the truth was that it could not be reached. No cause here says "save"
  /// unless a save is what failed.
  String headline() => switch (kind) {
        StorageCause.noSpace =>
          tr('No space left on the phone. Free some space, then save again.'),
        StorageCause.noPermission =>
          tr('The app is not allowed to write to that folder.'),
        StorageCause.pathMissing => tr('The folder is not there any more.'),
        StorageCause.noProject => tr('No project open'),
        StorageCause.badNumber => trf('{0} is not a number.', <String>[step]),
        StorageCause.emptyName =>
          tr('A project needs a name, so nothing was saved.'),
        StorageCause.noFolder => tr(
            'There is no place on the device the app can write to, so the work will not be kept.'),
        StorageCause.corruptFile => tr(
            'The project cannot be read, and the work in it is not safe to build on.'),
        StorageCause.writeRefused =>
          '${tr('The save did not complete.')} · $step',
        StorageCause.migrationFailed =>
          tr('The old projects could not be carried over. Nothing was deleted: '
              'they are still in the old folder, and saving is not what failed.'),
        StorageCause.deleteFailed => tr('The project cannot be deleted.'),
        // Nothing classified it, so the sentence says everything the failure
        // knows: the step, the place and the platform's own words.
        StorageCause.unknown => details(),
      };

  /// The technical line, for the reader who asks: the step, the path and the
  /// platform's own words, unchanged.
  String details() => trf(
        'Could not {0}. Path: {1}. Reason: {2}',
        <String>[step, path, cause],
      );

  /// One sentence a person can act on, in the reader's language. The words are
  /// the dictionary's, so the guard that keeps Arabic out of the source sees
  /// them there and not here.
  String sentence() => headline();
}

/// The operations the store needs from whatever is holding the files. The app
/// hands it a real folder; a test hands it one in /tmp.
abstract class ProjectFiles {
  /// Every project file's name, unsorted.
  Future<List<String>> names();

  Future<bool> exists(String name);

  Future<String> read(String name);

  Future<void> write(String name, String contents);

  Future<void> delete(String name);

  /// Where the files are, for a message that names a place.
  String get path;
}

/// The phone's own folder, as a [ProjectFiles].
class IoProjectFiles implements ProjectFiles {
  IoProjectFiles(this.directory);

  final Directory directory;

  @override
  String get path => directory.path;

  @override
  Future<List<String>> names() async {
    final List<String> out = <String>[];
    await for (final FileSystemEntity e in directory.list()) {
      if (e is File && e.path.endsWith('.json')) {
        out.add(e.uri.pathSegments.last);
      }
    }
    out.sort();
    return out;
  }

  @override
  Future<bool> exists(String name) => File('${directory.path}/$name').exists();

  @override
  Future<String> read(String name) =>
      File('${directory.path}/$name').readAsString();

  /// A counter behind the temp name, so two writes that start in the same
  /// microsecond still get two names.
  static int _temps = 0;

  @override
  Future<void> write(String name, String contents) async {
    // Written beside the target and moved into place: a phone that dies
    // mid-write leaves the old file whole, not half of a new one.
    //
    // The temp name is this write's own. It used to be one name per project
    // (`.$name.tmp`), so two writes to one project shared it: the first rename
    // took the file away and the second failed with PathNotFound - a save that
    // failed and said nothing. Two stores writing one project (a screen that
    // built its own, then the app's) are exactly that case.
    final File target = File('${directory.path}/$name');
    final String stamp =
        '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${(_temps++).toRadixString(36)}';
    final File temp = File('${directory.path}/.$name.$stamp.tmp');
    try {
      await temp.writeAsString(contents, flush: true);
      await temp.rename(target.path);
    } finally {
      // A rename that failed leaves the temp file behind. It is not a project
      // (names() lists .json only), but it is litter on his phone.
      if (await temp.exists()) {
        try {
          await temp.delete();
        } catch (_) {}
      }
    }
  }

  @override
  Future<void> delete(String name) async {
    final File f = File('${directory.path}/$name');
    if (await f.exists()) await f.delete();
  }
}

/// Opens the folder the projects live in, creating it when it is not there.
///
/// Documents first, then support, then temporary: the first one the platform
/// lets the app write to is the one it uses. A folder that cannot be found or
/// made is a [StorageFailure] naming every place that was tried - the app then
/// runs and says it cannot keep the work, which is the truth, instead of
/// pretending the work is kept.
Future<ProjectFiles> openProjectFiles({String? rootPath}) async {
  if (rootPath != null) {
    final Directory dir = Directory(rootPath);
    if (!await dir.exists()) await dir.create(recursive: true);
    return IoProjectFiles(dir);
  }

  final List<String> attempts = <String>[];
  Directory? base;
  for (final Future<Directory> Function() candidate in <Future<Directory> Function()>[
    getApplicationDocumentsDirectory,
    getApplicationSupportDirectory,
    getTemporaryDirectory,
    // The fourth, and only reached when the three inside the app's own folder
    // have all refused: the app's own folder on external storage, which is
    // still this app's and needs no permission on Android 11+. It is a way out
    // when the private ones are not writable, not a new home.
    // getExternalStorageDirectory answers Directory?: the platform can say it
    // has no external folder, and a null is not a folder to try. The candidate
    // list is Directory, so a null throws here and the loop moves on.
    () async {
      final Directory? d = await getExternalStorageDirectory();
      if (d == null) throw StateError('no external storage directory');
      return d;
    },
  ]) {
    try {
      final Directory dir = await candidate();
      if (!await dir.exists()) await dir.create(recursive: true);
      base = dir;
      break;
    } catch (e) {
      attempts.add('$e');
    }
  }
  if (base == null) {
    throw StorageFailure(
      'find a folder the app can write to',
      '(documents, support, temporary)',
      attempts.join(' | '),
    );
  }

  final Directory next = Directory('${base.path}/$kProjectsFolder');
  final Directory legacy = Directory('${base.path}/$kLegacyProjectsFolder');
  try {
    return IoProjectFiles(await openOrMigrate(next, legacy));
  } catch (e) {
    // Carrying the old build's projects over is not opening the folder, and it
    // is certainly not saving: a message that says «the save did not complete»
    // over a migration tells the engineer his work is gone when it is sitting
    // in the old folder untouched. Nothing in the copy deletes the original.
    throw StorageFailure(
      'carry the old projects over',
      legacy.path,
      '$e',
    );
  }
}

/// The folder, with the old build's projects carried into it.
///
/// A phone that has run the first builds has his projects in the old folder,
/// and losing one of those is not acceptable. Every file the new folder does
/// not already hold is copied over; nothing is deleted from the old one, so a
/// failed copy leaves the original where it was.
/// Visible so the marker can be tested: the bug it carried - a marker written
/// and never read, so the copy was redone on every launch - is invisible from
/// the outside, because the copy is idempotent and only slow.
@visibleForTesting
Future<Directory> openOrMigrate(Directory next, Directory legacy) async {
  if (!await next.exists()) await next.create(recursive: true);
  // The marker is read before anything else. It says the old folder has been
  // carried over already, and it used to be read AFTER the copy loop - so the
  // marker it wrote was never consulted, the listing and the comparison ran on
  // every launch forever, and the cost grew with every project he saved. A
  // marker that is written and never read is not a marker.
  final File marker = File('${next.path}/$kMigrationMarker');
  if (await marker.exists()) return next;
  if (!await legacy.exists()) return next;

  // Async listing: `listSync` on the main isolate blocks the frame that is
  // waiting for this to finish, and the whole launch waits on it.
  final Set<String> have = <String>{
    await for (final FileSystemEntity e in next.list())
      if (e is File) e.uri.pathSegments.last,
  };
  await for (final FileSystemEntity e in legacy.list()) {
    if (e is! File || !e.path.endsWith('.json')) continue;
    final String name = e.uri.pathSegments.last;
    if (have.contains(name)) continue;
    await e.copy('${next.path}/$name');
  }
  await marker.writeAsString(
    jsonEncode(<String, String>{'from': legacy.path}),
    flush: true,
  );
  return next;
}
