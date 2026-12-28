// The projects on this phone, and the one that is open.
//
// Two rules shape this file, both of them paid for in the old app:
//
// 1. A save is a result, not a side effect. [save] answers with [SaveResult]:
//    ok, when, and - when it failed - the step, the path and the platform's
//    words. A screen shows that answer. A save that fails and says nothing is
//    how "new project does nothing" and "the thickness reverts" reached him
//    five times.
//
// 2. Opening a project loads the project, not its name. [open] reads the file
//    and returns the whole [Project]; nothing in this file keeps a name beside
//    a project that came from somewhere else.
import 'dart:convert';

import '../engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';
import 'project_files.dart';

/// What a save did. A success carries when it landed; a failure carries the
/// [StorageFailure] so the screen can print the step and the path.
class SaveResult {
  const SaveResult.saved(this.at) : failure = null;
  const SaveResult.failed(this.failure) : at = null;

  final DateTime? at;
  final StorageFailure? failure;

  bool get ok => failure == null;

  /// One sentence for the reader, in their language. A success is short; a
  /// failure names what failed.
  String sentence() {
    if (ok) return tr('Saved');
    return failure!.sentence();
  }
}

/// The projects folder, and which project is open.
class ProjectStore {
  ProjectStore({ProjectFiles? files, this.folderPath}) : _files = files;

  final ProjectFiles? _files;

  /// The folder the app was told to use, when a test or a screen set one.
  final String? folderPath;

  Project? _active;

  /// The project that is open. Null when the app has none open - not a sample
  /// project, because a sample that looks open is a project he did not make.
  Project? get active => _active;

  void setActive(Project? p) => _active = p;

  /// The last failure this store hit, kept so a screen can print it after the
  /// call that returned it has gone out of scope.
  StorageFailure? lastFailure;

  Future<ProjectFiles>? _opening;

  Future<ProjectFiles> files() {
    final ProjectFiles? held = _files;
    if (held != null) return Future<ProjectFiles>.value(held);
    return _opening ??= openProjectFiles(rootPath: folderPath);
  }

  /// Every project on the phone, newest edit first.
  ///
  /// A file that will not parse is skipped and named in [lastFailure] rather
  /// than taking the whole list down: one corrupt file must not hide the rest
  /// of his work.
  Future<List<Project>> list() async {
    final ProjectFiles files;
    try {
      files = await this.files();
    } on StorageFailure catch (e) {
      lastFailure = e;
      return <Project>[];
    }
    final List<Project> out = <Project>[];
    for (final String name in await files.names()) {
      try {
        out.add(Project.fromJson(
          jsonDecode(await files.read(name)) as Map<String, dynamic>,
        ));
      } catch (e) {
        lastFailure = StorageFailure('read $name', files.path, '$e');
      }
    }
    out.sort((Project a, Project b) => b.modified.compareTo(a.modified));
    return out;
  }

  /// One file's project, whole. Throws [StorageFailure] when the file cannot be
  /// read or does not parse: a project that cannot be loaded is not opened.
  Future<Project> read(String fileName) async {
    final ProjectFiles files;
    try {
      files = await this.files();
    } on StorageFailure catch (e) {
      lastFailure = e;
      rethrow;
    }
    try {
      final Project p = Project.fromJson(
        jsonDecode(await files.read(fileName)) as Map<String, dynamic>,
      );
      return p;
    } catch (e) {
      final StorageFailure failure =
          StorageFailure('read $fileName', files.path, '$e');
      lastFailure = failure;
      throw failure;
    }
  }

  /// A new project, empty of values and already written to the phone.
  ///
  /// It is saved before it is returned, so a project the list shows is a
  /// project the phone holds. A save that fails is the caller's to show: the
  /// project is still returned, and the result says the file is not there.
  Future<(Project, SaveResult)> create(String name) async {
    final String label = name.trim();
    final Project p = Project(name: label.isEmpty ? tr('Untitled project') : label);
    final SaveResult saved = await save(p);
    _active = p;
    return (p, saved);
  }

  /// Writes the project. Never throws: the answer is the result.
  Future<SaveResult> save(Project p) async {
    final ProjectFiles files;
    try {
      files = await this.files();
    } on StorageFailure catch (e) {
      lastFailure = e;
      return SaveResult.failed(e);
    }
    try {
      p.modified = DateTime.now();
      await files.write('${p.id}.json', jsonEncode(p.toJson()));
      return SaveResult.saved(p.modified);
    } catch (e) {
      final StorageFailure failure =
          StorageFailure('save ${p.name}', files.path, '$e');
      lastFailure = failure;
      return SaveResult.failed(failure);
    }
  }

  /// Writes a project exactly as it came out of a file.
  ///
  /// [save] stamps "now" on `modified`, because saving is editing. An import is
  /// not editing: the project's own `modified` is what tells two copies apart -
  /// his phone's and the one in the file - and rewriting it on the way in would
  /// make every imported project look edited today and quietly win every
  /// comparison afterwards.
  Future<SaveResult> writeAsIs(Project p) async {
    final ProjectFiles files;
    try {
      files = await this.files();
    } on StorageFailure catch (e) {
      lastFailure = e;
      return SaveResult.failed(e);
    }
    try {
      await files.write('${p.id}.json', jsonEncode(p.toJson()));
      return SaveResult.saved(p.modified);
    } catch (e) {
      final StorageFailure failure =
          StorageFailure('import ${p.name}', files.path, '$e');
      lastFailure = failure;
      return SaveResult.failed(failure);
    }
  }

  /// Renames a project: the label changes, the file does not move, because the
  /// file is named by the id the project was made with.
  Future<(Project, SaveResult)> rename(Project p, String newName) async {
    final String name = newName.trim();
    if (name.isEmpty) {
      return (p, SaveResult.failed(StorageFailure(
        'rename ${p.name}',
        (await files()).path,
        'the name is empty',
      )));
    }
    p.name = name;
    return (p, await save(p));
  }

  /// Removes the project's file. Answers whether the phone no longer holds it.
  Future<bool> delete(Project p) async {
    final ProjectFiles files;
    try {
      files = await this.files();
    } on StorageFailure catch (e) {
      lastFailure = e;
      return false;
    }
    try {
      await files.delete('${p.id}.json');
      if (_active?.id == p.id) _active = null;
      return true;
    } catch (e) {
      lastFailure = StorageFailure('delete ${p.name}', files.path, '$e');
      return false;
    }
  }
}
