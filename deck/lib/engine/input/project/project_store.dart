// The projects on the phone: what is there, what one is called, and how one is
// written.
//
// It carries no engineering. The Project model it stores lives in project.dart,
// beside the inputs, because a model that reads a value should not have to
// import the file layer to get it. This file is the file layer.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../tools/number_input.dart';
import 'project.dart';
import 'storage/project_files.dart';

class StorageFailure implements Exception {
  StorageFailure(this.step, this.path, this.cause);

  final String step;
  final String path;
  final Object cause;

  @override
  String toString() => 'StorageFailure($step): $path: $cause';
}

class ProjectStore {
  ProjectStore({Directory? root, Directory? docsRoot})
    : _rootPath = root?.path,
      _docsPath = docsRoot?.path;

  final String? _rootPath;

  /// Stands in for the phone's documents directory in a test, so the rename can
  /// be exercised against a tree that looks like a phone's.
  final String? _docsPath;

  /// The platform's files, opened once. Two backends sit behind it: the phone's
  /// folders and the browser's storage.
  ProjectFiles? _files;
  String? _folder;
  Timer? _debounce;
  Project? _active;

  Project? get active => _active;

  /// The folder this store is actually reading, for the screen that names it.
  String get folderName => _folder ?? kProjectsFolder;

  void setActive(Project p) => _active = p;

  /// What the store had to say while reading: a file it could not remove after
  /// migrating it, or two files that turned out to be one project. A screen
  /// shows these; the store never hides them and never deletes anything to make
  /// one go away.
  final List<String> migrationNotes = <String>[];

  /// Where the app keeps its projects, as the platform's own storage.
  ///
  /// Everything goes through here, and here is overridable: a test that needs a
  /// store which cannot write replaces this one method and every write in the
  /// store then meets the failure a phone would.
  Future<ProjectFiles> directory() async {
    final open = _files ??= await openProjectFiles(
      rootPath: _rootPath,
      docsPath: _docsPath,
    );
    // The folder the store actually ended up in: a store that stayed in the old
    // folder after a refused migration must name that one, not the one it never
    // reached.
    _folder = open.folderName;
    return open;
  }

  Future<List<Project>> list() async {
    final files = await directory();
    final out = <Project>[];
    for (final name in await files.names()) {
      final p = await _readName(files, name);
      if (p != null) out.add(p);
    }
    out.sort((a, b) => b.modified.compareTo(a.modified));
    _markDuplicates(out);
    return out;
  }

  /// Marks the projects that carry the same numbers as another one.
  ///
  /// The rename bug wrote a second file for one project, so a phone that ran
  /// the old build can hold two files whose contents are the same building. The
  /// migration gives each its own id, and both would be listed: to the engineer
  /// that is one project twice. They are marked here and the screen asks; the
  /// store never deletes one of them, because the copy that looks older may be
  /// the one he went on editing.
  void _markDuplicates(List<Project> projects) {
    final byContent = <String, List<Project>>{};
    for (final p in projects) {
      p.duplicates = <Project>[];
      byContent.putIfAbsent(_fingerprint(p), () => <Project>[]).add(p);
    }
    for (final group in byContent.values) {
      if (group.length < 2) continue;
      for (final p in group) {
        p.duplicates = group.where((q) => !identical(q, p)).toList();
      }
    }
  }

  /// What the project holds, without its name or its timestamps: two files that
  /// differ only in the name he typed and in when they were written are one
  /// project.
  String _fingerprint(Project p) {
    final modules = p.modules.keys.toList()..sort();
    final buffer = StringBuffer();
    for (final m in modules) {
      final keys = p.modules[m]!.keys.toList()..sort();
      buffer.write(m);
      buffer.write('{');
      for (final k in keys) {
        buffer.write(k);
        buffer.write('=');
        buffer.write(jsonEncode(p.modules[m]![k]));
        buffer.write(';');
      }
      buffer.write('}');
    }
    return buffer.toString();
  }

  Future<Project?> _readName(ProjectFiles files, String name) async {
    try {
      final text = await files.read(name);
      if (text == null) return null;
      final json = jsonDecode(text);
      final Project? p;
      if (json is Map<String, dynamic>) {
        p = Project.fromJson(json);
      } else if (json is Map) {
        p = Project.fromJson(json.map((a, b) => MapEntry('$a', b)));
      } else {
        p = null;
      }
      if (p != null && p.fileName != name) {
        // A file from before the id existed: it is written under its own id and
        // the old name is removed, once. A file left behind is exactly the
        // duplicate this migration exists to stop, so a failed removal is
        // reported rather than swallowed.
        await _write(p);
        try {
          await files.remove(name);
        } catch (e) {
          migrationNotes.add(
            '$name could not be removed after the project was written as '
            '${p.fileName}: $e',
          );
        }
      }
      if (p != null) return p;
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    } catch (_) {
      // One unreadable file must not hide every other project. A throw here
      // used to escape list() and leave the screen on its spinner, which reads
      // as "all my projects are gone".
      return null;
    }
    return null;
  }

  Future<Project> create(
    String name, {
    String? sourceBuild,
    String? sourceSha,
  }) async {
    final p = Project(
      name: name,
      sourceBuild: sourceBuild,
      sourceSha: sourceSha,
    );
    await save(p);
    _active = p;
    return p;
  }

  /// Atomic: write the temp file, flush it, then rename over the target. A
  /// rename within one directory is atomic on Android's filesystems, so a kill
  /// during a save leaves either the old file or the new one, never a partial.
  /// A project with the geometry the user typed, saved to disk and made the
  /// active one. This is the whole of "create a project": the name alone made a
  /// project that had nothing in it.
  Future<Project> createWithGeometry({
    required String name,
    required List<double> xSpans,
    required List<double> ySpans,
    required int floors,
    required double storeyHeightM,
  }) async {
    final p = await create(name);
    p.setValue('model', 'xSpans', xSpans);
    p.setValue('model', 'ySpans', ySpans);
    p.setValue('model', 'floors', floors);
    p.setValue('model', 'storeyHeightM', storeyHeightM);
    p.setValue(
      'model',
      'storeyHeights',
      List<double>.filled(floors < 1 ? 1 : floors, storeyHeightM),
    );
    // The column side, the beam width and the slab thickness are not written
    // here. A project created with a 500 mm column nobody chose is designed on
    // 500 mm, and the user never sees the choice being made: the screen says
    // 'not defined' instead, and the design names what it is missing.
    await save(p);
    setActive(p);
    return p;
  }

  /// Writes go one at a time. Two screens can flush at the same instant (a
  /// language switch, then the screen that switched it closing), and two
  /// writes to one file race: the second rename finds the first one's temp
  /// file already gone and fails with PathNotFound. Chaining them keeps the
  /// order the app asked for and leaves one temp file at a time.
  Future<void>? _writes;

  Future<void> save(Project p) {
    // The first write starts in the caller's own turn; later ones wait for it.
    // Chaining even the first one through a completed future cost a microtask
    // hop that a caller awaiting the save could not see in a widget test, and a
    // save that never settles is exactly the "Saving..." that never ends.
    final previous = _writes;
    final next = previous == null ? _write(p) : previous.then((_) => _write(p));
    _writes = next.catchError((Object _) {});
    return next;
  }

  Future<void> _write(Project p) async {
    if (_removed.contains(p.id)) return;
    final files = await directory();
    p.modified = DateTime.now();
    // Compact, not indented: the file is read by the app and by nothing else,
    // and the indentation was doubling its size on every save and every read.
    await files.write(p.fileName, jsonEncode(p.toJson()));
    _active = p;
  }

  /// Debounced save for typing: several keystrokes in a row produce one write.
  void saveSoon(
    Project p, {
    Duration after = const Duration(milliseconds: 400),
  }) {
    _debounce?.cancel();
    _debounce = Timer(after, () {
      // Fire and forget: a failed write is reported by the next explicit save.
      unawaited(save(p));
    });
  }

  Future<void> flush(Project p) async {
    _debounce?.cancel();
    _debounce = null;
    await save(p);
  }

  /// Ids whose file has been removed. A save that was already in the queue - the
  /// 400 ms one a keystroke starts, or a write the last screen began - would
  /// otherwise land after the file is gone and put the project back, and the
  /// list would show it again on the next read. The delete waits for the queue
  /// and then refuses every later write for that id.
  final Set<String> _removed = <String>{};

  Future<void> delete(Project p) async {
    final files = await directory();
    _removed.add(p.id);
    _debounce?.cancel();
    _debounce = null;
    try {
      await _writes;
    } catch (_) {
      // A failed write before the delete is not the delete's problem.
    }
    await files.remove(p.fileName);
    if (_active?.fileName == p.fileName) _active = null;
  }

  /// Renames a project: the new file is written and verified before the old one
  /// is removed, so a rename that fails leaves the project exactly as it was.
  ///
  /// The old order was the reverse - remove, then write - and any failure in
  /// between left the project with no file at all. A name whose slug lands on
  /// another project's file is refused rather than overwritten: two projects
  /// cannot share one file, and losing one of them to a typo is not a rename.
  Future<Project> rename(Project p, String newName) async {
    final name = newName.trim();
    if (name.isEmpty) {
      throw StorageFailure('rename', p.fileName, 'the name is empty');
    }
    // A rename is a label change, not a move. The file is named after the
    // project's id, so nothing on disk has to be created or removed: the whole
    // class of failure where a new file was written and the old one was left
    // behind - the list then showing the project twice, once under each name -
    // cannot happen.
    final oldDisplay = p.name;
    p.name = name;
    try {
      await save(p);
    } catch (_) {
      p.name = oldDisplay;
      rethrow;
    }
    return p;
  }

  Future<Project> duplicate(Project p, String newName) async {
    final copy = Project(
      name: newName,
      modules: {
        for (final e in p.modules.entries)
          e.key: Map<String, dynamic>.from(e.value),
      },
      sourceBuild: p.sourceBuild,
      sourceSha: p.sourceSha,
    );
    await save(copy);
    return copy;
  }

  /// A human-readable path for the project screen: where the file actually is.
  Future<String> pathOf(Project p) async {
    final files = await directory();
    return files.describe(p.fileName);
  }

  void dispose() {
    _debounce?.cancel();
    _debounce = null;
  }
}
