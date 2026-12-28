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

import 'package:path_provider/path_provider.dart';

import '../engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';

/// The classes of storage failure a person can act on. Anything else is
/// "the save did not complete", which is the truth without the jargon.
enum StorageCause { noSpace, noPermission, pathMissing, unknown }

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
    return StorageCause.unknown;
  }

  /// The sentence a screen prints: what happened and what to do about it, in
  /// the reader's language, from the key table.
  String headline() => tr(switch (kind) {
        StorageCause.noSpace =>
          'No space left on the phone. Free some space, then save again.',
        StorageCause.noPermission =>
          'The app is not allowed to write to that folder.',
        StorageCause.pathMissing => 'The folder is not there any more.',
        StorageCause.unknown => 'The save did not complete.',
      });

  /// The technical line, for the reader who asks: the step and the platform's
  /// own words, unchanged.
  ///
  /// The path is deliberately not here. A phone's own folder path is not
  /// something he can act on, and printing it on screen turns a sentence about
  /// a full disk into a line of machine text. It is kept in [forLog], which the
  /// fault report carries and the screen never shows.
  String details() => trf(
        'Could not {0}. Reason: {1}',
        <String>[step, withoutPaths(cause)],
      );

  /// The whole line, path included, for the fault record.
  String forLog() => 'StorageFailure($step): $path: $cause';

  /// One sentence a person can act on, in the reader's language. The words are
  /// the dictionary's, so the guard that keeps Arabic out of the source sees
  /// them there and not here.
  String sentence() => headline();
}

/// The platform's own words with the machine's paths taken out.
///
/// The OS writes its exception as "FileSystemException: ..., path = '/data/
/// user/0/.../projects'". Dropping the path from our own template is not enough:
/// the sentence a person reads must not carry a folder he cannot act on, and a
/// diagnostic line is still a line on his screen.
String withoutPaths(String cause) {
  var out = cause.replaceAll(
    RegExp(r"path\s*=\s*'[^']*'"),
    'path = <hidden>',
  );
  out = out.replaceAll(RegExp(r'path\s*=\s*"[^"]*"'), 'path = <hidden>');
  // A bare absolute path, with or without a file after it.
  out = out.replaceAll(RegExp(r'(?<![\w:])/[\w.\-]+(?:/[\w.\-]+)*'), '<path>');
  return out;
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

  @override
  Future<void> write(String name, String contents) async {
    // Written beside the target and moved into place: a phone that dies
    // mid-write leaves the old file whole, not half of a new one.
    final File target = File('${directory.path}/$name');
    final File temp = File('${directory.path}/.$name.tmp');
    await temp.writeAsString(contents, flush: true);
    await temp.rename(target.path);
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
    return IoProjectFiles(await _openOrMigrate(next, legacy));
  } catch (e) {
    throw StorageFailure('open the projects folder', next.path, '$e');
  }
}

/// The folder, with the old build's projects carried into it.
///
/// A phone that has run the first builds has his projects in the old folder,
/// and losing one of those is not acceptable. Every file the new folder does
/// not already hold is copied over; nothing is deleted from the old one, so a
/// failed copy leaves the original where it was.
Future<Directory> _openOrMigrate(Directory next, Directory legacy) async {
  if (!await next.exists()) await next.create(recursive: true);
  if (!await legacy.exists()) return next;

  final Set<String> have = <String>{
    for (final FileSystemEntity e in next.listSync())
      if (e is File) e.uri.pathSegments.last,
  };
  await for (final FileSystemEntity e in legacy.list()) {
    if (e is! File || !e.path.endsWith('.json')) continue;
    final String name = e.uri.pathSegments.last;
    if (have.contains(name)) continue;
    await e.copy('${next.path}/$name');
  }
  final File marker = File('${next.path}/$kMigrationMarker');
  if (!await marker.exists()) {
    await marker.writeAsString(
      jsonEncode(<String, String>{'from': legacy.path}),
      flush: true,
    );
  }
  return next;
}
