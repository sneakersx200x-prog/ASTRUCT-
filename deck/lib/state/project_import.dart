// Writing an import onto the phone, after he has been asked.
//
// Nothing here decides whether to overwrite: [planImport] answers that and the
// screen asks him. This file is the writing half, and it is separate so the
// question can be shown before a single byte is written.
import '../engine/input/project/project.dart';
import '../engine/input/project/project_export.dart';
import 'project_store.dart';

/// What an import did, in numbers a screen can print.
class ImportOutcome {
  ImportOutcome({
    this.added = 0,
    this.replaced = 0,
    this.renamed = 0,
    List<String>? failures,
  }) : failures = failures ?? <String>[];

  int added;
  int replaced;

  /// Projects that met another project with the same name: they came in under a
  /// new name rather than leaving two projects called the same thing.
  int renamed;

  /// One line per project that could not be written, with the store's own
  /// reason. Empty means everything landed.
  final List<String> failures;

  int get written => added + replaced + renamed;

  bool get ok => failures.isEmpty;
}

/// Writes every step of [plan].
///
/// The caller shows [ImportPlan.clashes] to the engineer first: this function
/// assumes the question has been asked and answered, and it never asks.
Future<ImportOutcome> applyImport(ProjectStore store, ImportPlan plan) async {
  final ImportOutcome outcome = ImportOutcome();
  for (final ImportStep step in plan.steps) {
    Project project = step.project;
    switch (step.action) {
      case ImportAction.added:
        final SaveResult r = await store.writeAsIs(project);
        if (r.ok) {
          outcome.added++;
        } else {
          outcome.failures.add('${project.name}: ${r.sentence()}');
        }
      case ImportAction.replaced:
        // The same id means the same file: writing it replaces the copy on the
        // phone, which is what he agreed to.
        final SaveResult r = await store.writeAsIs(project);
        if (r.ok) {
          outcome.replaced++;
        } else {
          outcome.failures.add('${project.name}: ${r.sentence()}');
        }
      case ImportAction.named:
        // A different project already carries this name. It comes in under its
        // own id and a name that says it is the second one, rather than
        // replacing a project he did not mean to touch or leaving two files
        // that look identical in the list.
        project = Project(
          name: '${step.project.name} (2)',
          engineVersion: step.project.engineVersion,
          modules: <String, Map<String, dynamic>>{
            for (final MapEntry<String, Map<String, dynamic>> m
                in step.project.modules.entries)
              m.key: Map<String, dynamic>.of(m.value),
          },
          sourceBuild: step.project.sourceBuild,
          sourceSha: step.project.sourceSha,
          created: step.project.created,
          modified: step.project.modified,
        );
        final SaveResult r = await store.writeAsIs(project);
        if (r.ok) {
          outcome.renamed++;
        } else {
          outcome.failures.add('${project.name}: ${r.sentence()}');
        }
    }
  }
  return outcome;
}
