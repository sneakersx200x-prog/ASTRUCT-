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

/// The clock a save is stamped with.
///
/// One source, so a test can fix it: a screenshot that carries the wall clock
/// is a baseline that moves on its own, and the census goldens changed on every
/// run for exactly that reason. Nothing else in the store reads the time.
DateTime Function() saveClock = DateTime.now;

/// What a save did. A success carries when it landed; a failure carries the
/// [StorageFailure] so the screen can print the step and the path.
class SaveResult {
  const SaveResult.saved(this.at, {this.relocated = false}) : failure = null;
  const SaveResult.failed(this.failure)
      : at = null,
        relocated = false;

  final DateTime? at;
  final StorageFailure? failure;

  /// True when the write landed somewhere other than where it started: the
  /// folder the app had opened was gone, it made the folder again, and the
  /// project was written there. It is a save, not a failure - and it is not the
  /// same sentence as "saved", because his file is not where it was.
  final bool relocated;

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
  ProjectStore({
    ProjectFiles? files,
    this.folderPath,
    Future<ProjectFiles> Function()? opener,
  }) : _files = files,
       _open = opener;

  /// The folder, once it has opened. Not final: a failed open is cleared so the
  /// next call can try again.
  ProjectFiles? _files;

  /// How the folder is opened when no [ProjectFiles] was handed in. A test
  /// hands one in to fail the open once and see the retry.
  final Future<ProjectFiles> Function()? _open;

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

  /// The folder, opened once.
  ///
  /// A failed open is not kept. The future used to be stored whether it
  /// succeeded or not, so one transient failure - the folder not there on the
  /// first call, the platform not answering yet - made every later read and
  /// write in the session fail with that first error, and nothing could bring
  /// it back. The next call tries again.
  Future<ProjectFiles> files() {
    final ProjectFiles? held = _files;
    if (held != null) return Future<ProjectFiles>.value(held);
    final Future<ProjectFiles>? pending = _opening;
    if (pending != null) return pending;
    final Future<ProjectFiles> Function() open =
        _open ?? () => openProjectFiles(rootPath: folderPath);
    final Future<ProjectFiles> attempt = open().then(
      (ProjectFiles opened) {
        _files = opened;
        return opened;
      },
      onError: (Object e, StackTrace s) {
        _opening = null;
        return Future<ProjectFiles>.error(e, s);
      },
    );
    _opening = attempt;
    return attempt;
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
    // What carries the stair's landing. The stair engine refuses a stair whose
    // landing edge stands on nothing, and it refuses it by naming that input;
    // a refusal that names an input no screen can take is a dead end. So the
    // value starts in the project, where the stair page shows it and he can
    // change it. It is a value in his project, not a default in the engine: a
    // stair designed on a support he never saw is another building's stair.
    p.setValue('stair', 'landingSupport', 'beam');
    final SaveResult saved = await save(p);
    _active = p;
    return (p, saved);
  }

  /// The write in flight, and the ones queued behind it.
  Future<void>? _writes;

  /// Writes the project. Never throws: the answer is the result.
  ///
  /// Writes go one at a time, in the order the app asked for them. Two writes
  /// to one file that overlap are a race on the file layer's temp file: the
  /// first rename takes it and the second fails with PathNotFound, which is a
  /// save that failed and said nothing. The old store chained its writes for
  /// this reason; this one had lost the chain.
  Future<SaveResult> save(Project p) {
    final Future<SaveResult> next =
        (_writes ?? Future<void>.value()).then((_) => _write(p));
    // The chain's own copy never fails: a failed save is the caller's answer,
    // and it must not stop the write queued behind it.
    _writes = next.then((_) {}, onError: (Object _) {});
    return next;
  }

  Future<SaveResult> _write(Project p) async {
    final ProjectFiles files;
    try {
      files = await this.files();
    } on StorageFailure catch (e) {
      lastFailure = e;
      return SaveResult.failed(e);
    }
    // The timestamp moves when the file is on the phone, not before. A save
    // that failed used to stamp the project first, and the list sorts by that
    // stamp: a file that was never written went to the top of the list as the
    // newest edit, which reads as "saved".
    final DateTime before = p.modified;
    final DateTime at = saveClock();
    p.modified = at;
    // A number JSON cannot hold is refused here, before the encode throws,
    // because the throw names no field and the failure it leaves behind stops
    // every later save of the same project.
    final String? bad = p.firstNonFiniteValue();
    if (bad != null) {
      p.modified = before;
      final StorageFailure failure = StorageFailure(
        // The field is in the step, so the sentence can name it.
        'save ${p.name}: $bad',
        files.path,
        'the number in $bad is not finite',
      );
      lastFailure = failure;
      return SaveResult.failed(failure);
    }
    final String json = jsonEncode(p.toJson());
    try {
      await files.write('${p.id}.json', json);
      lastFailure = null;
      return SaveResult.saved(at);
    } catch (e) {
      // The folder can go while the app is running: the platform clears its
      // temporary folder, or the folder the app made is removed under it. The
      // test never sees this - it makes its own folder and nothing deletes it -
      // and the phone sees it as «the save did not complete» over a file that
      // is nowhere. One retry on a folder made again, and the answer says the
      // file moved instead of saying the save failed.
      final StorageFailure first =
          StorageFailure('save ${p.name}', files.path, '$e');
      if (first.kind == StorageCause.pathMissing) {
        _files = null;
        _opening = null;
        // The folder it opened again, kept outside the try so a failure on the
        // retry can name the path it actually tried.
        ProjectFiles? again;
        try {
          again = await this.files();
          await again.write('${p.id}.json', json);
          lastFailure = null;
          return SaveResult.saved(at, relocated: true);
        } catch (e2) {
          p.modified = before;
          final StorageFailure failure =
              StorageFailure('save ${p.name}', again?.path ?? files.path, '$e2');
          lastFailure = failure;
          return SaveResult.failed(failure);
        }
      }
      p.modified = before;
      lastFailure = first;
      return SaveResult.failed(first);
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
