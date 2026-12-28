// A project, in one file he can keep.
//
// The reason this exists is not convenience. An app is replaced only by a file
// signed with the same key; if that key is ever lost, every project on the phone
// has to be removed with the app. So the projects have to be able to leave the
// phone as a file, and come back into a fresh install without losing a number.
//
// Two rules:
//
// 1. The export is the project, not a summary of it. Every module, every key,
//    every value - the same map the app writes to disk - so an import restores
//    the numbers he typed and not the numbers a reader thought were important.
//
// 2. A file that does not carry what it claims is refused by name. "The import
//    failed" is not something anyone can act on; "missing modules" says which
//    field the file lost.
import 'dart:convert';

import 'project.dart';

/// What the file says it is. A file without this is not one of ours, and is
/// refused rather than guessed at: importing a stranger's JSON as a project
/// would make an empty project look like his.
const String kExportMarker = 'astruct-project-export';

/// The shape of this file, not of the project inside it. Bumped when the
/// envelope changes; the project carries its own `schema`.
const int kExportFormat = 1;

/// Why a file could not be read, in the words a screen can print.
class ExportFailure {
  const ExportFailure(this.reason, [this.detail = '']);

  /// 'notjson' | 'notaexport' | 'format' | 'noprojects' | 'badproject'
  final String reason;

  /// The field or the index that broke, when there is one.
  final String detail;

  String get sentence => detail.isEmpty ? reason : '$reason: $detail';
}

/// The projects a file carried, or why it carried none.
class ExportRead {
  const ExportRead.ok(List<Project> this.projects) : failure = null;
  const ExportRead.failed(ExportFailure this.failure) : projects = null;

  final List<Project>? projects;
  final ExportFailure? failure;

  bool get ok => projects != null;
}

/// One project, as the text of a file.
String encodeProject(Project p, {DateTime? at}) => _encode(<Project>[p], at: at);

/// Every project on the phone, in one file: the one that saves his work.
String encodeAll(List<Project> projects, {DateTime? at}) =>
    _encode(projects, at: at);

String _encode(List<Project> projects, {DateTime? at}) {
  final Map<String, Object?> body = <String, Object?>{
    'astruct': kExportMarker,
    'format': kExportFormat,
    // When the file was made, so two files of the same project can be told
    // apart without opening both. It is not the project's own timestamp.
    'exported': (at ?? DateTime.now()).toUtc().toIso8601String(),
    'count': projects.length,
    'projects': <Object?>[for (final Project p in projects) p.toJson()],
  };
  return const JsonEncoder.withIndent('  ').convert(body);
}

/// Reads a file back into projects.
///
/// A missing field is named. The project's own reader fills defaults for a file
/// written by an older build, and that is right for the app's own folder; it is
/// wrong here, where a default would hide a file that lost half its contents in
/// a transfer and would restore a project that looks fine and is not.
ExportRead decodeExport(String body) {
  Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException catch (e) {
    return ExportRead.failed(ExportFailure('notjson', e.message));
  }
  if (decoded is! Map) {
    return const ExportRead.failed(ExportFailure('notaexport', 'not an object'));
  }
  if (decoded['astruct'] != kExportMarker) {
    return const ExportRead.failed(ExportFailure('notaexport', 'no marker'));
  }
  final format = decoded['format'];
  if (format is! int) {
    return const ExportRead.failed(ExportFailure('format', 'missing'));
  }
  if (format > kExportFormat) {
    return ExportRead.failed(
      ExportFailure('format', '$format is newer than $kExportFormat'),
    );
  }
  final raw = decoded['projects'];
  if (raw is! List || raw.isEmpty) {
    return const ExportRead.failed(ExportFailure('noprojects'));
  }
  final List<Project> out = <Project>[];
  for (var i = 0; i < raw.length; i++) {
    final item = raw[i];
    if (item is! Map) {
      return ExportRead.failed(ExportFailure('badproject', '#$i is not an object'));
    }
    final Map<String, dynamic> json = item.map((k, v) => MapEntry('$k', v));
    // Every field the project is made of, checked by name. A file that lost one
    // of these is not a project with a default; it is a file that lost a field.
    for (final String key in const <String>[
      'schema',
      'engine',
      'id',
      'name',
      'created',
      'modified',
      'modules',
    ]) {
      if (!json.containsKey(key)) {
        return ExportRead.failed(ExportFailure('badproject', '#$i missing $key'));
      }
    }
    if (json['modules'] is! Map) {
      return ExportRead.failed(ExportFailure('badproject', '#$i modules not a map'));
    }
    try {
      out.add(Project.fromJson(json));
    } catch (e) {
      return ExportRead.failed(ExportFailure('badproject', '#$i $e'));
    }
  }
  return ExportRead.ok(out);
}

/// What importing one project would do to the projects already on the phone.
enum ImportAction {
  /// Nothing on the phone has this project: it is added.
  added,

  /// A project with the same id is already here. The file may be the newer copy
  /// or the older one; either way it replaces something, and he is asked.
  replaced,

  /// A different project already carries this name. Importing would leave two
  /// projects with one name, which is how a rename used to make a duplicate.
  named,
}

/// One project's fate, before anything is written.
class ImportStep {
  const ImportStep(this.project, this.action, {this.existing});

  final Project project;
  final ImportAction action;

  /// The project already on the phone that this one meets.
  final Project? existing;

  /// Whether the file's copy was edited after the one on the phone.
  bool get incomingIsNewer =>
      existing != null && project.modified.isAfter(existing!.modified);

  /// Whether anything on the phone is overwritten if this goes ahead.
  bool get overwrites => existing != null;
}

/// The whole plan, so a screen can ask one question and then write.
class ImportPlan {
  const ImportPlan(this.steps);

  final List<ImportStep> steps;

  /// The steps that replace or collide with something already here. Empty means
  /// the import is only additions and can go ahead without a question.
  List<ImportStep> get clashes =>
      steps.where((ImportStep s) => s.overwrites).toList();

  bool get needsConfirmation => clashes.isNotEmpty;
}

/// Works out what importing [incoming] would do, without writing anything.
ImportPlan planImport(List<Project> incoming, List<Project> existing) {
  final Map<String, Project> byId = <String, Project>{
    for (final Project p in existing) p.id: p,
  };
  final Map<String, Project> byName = <String, Project>{
    for (final Project p in existing) p.name: p,
  };
  final List<ImportStep> steps = <ImportStep>[];
  for (final Project p in incoming) {
    final Project? sameId = byId[p.id];
    if (sameId != null) {
      steps.add(ImportStep(p, ImportAction.replaced, existing: sameId));
      continue;
    }
    final Project? sameName = byName[p.name];
    if (sameName != null) {
      steps.add(ImportStep(p, ImportAction.named, existing: sameName));
      continue;
    }
    steps.add(ImportStep(p, ImportAction.added));
  }
  return ImportPlan(steps);
}
