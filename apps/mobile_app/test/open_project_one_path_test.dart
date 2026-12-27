// One path opens a project, and no screen writes the open project itself.
//
// `AppState.project = p` was written from two screens, and neither of them got
// what `openProject` does: adopt the stored theme and footings, seed the
// footings from the model, set the active project in the store, and bump the
// revision. A project made from the New project form therefore opened with no
// footings seeded - the project opened, and it was not open.
//
// This guard reads the source, because the defect is the shape of the code and
// not a number: a screen that assigns the open project is a second writer,
// whatever it assigns. It fails on the file and the line, so the fix is one
// edit and not a hunt.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/footings_project.dart';
import 'package:astruct/project_store.dart';

import 'schedule_materials_fixture.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('open-project-test');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.project = null;
    FootingsProject.resetShared();
  });

  tearDown(() async {
    AppState.instance.store.dispose();
    AppState.instance.project = null;
    FootingsProject.resetShared();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('opening a project seeds its footings and bumps the revision', () async {
    // A project with a model and a load on it: the footings are the app's to
    // seed from the chain. Without a load the seeding refuses on purpose - a
    // row carrying Pu = 0 designs at the 0.50 m minimum and looks like a
    // design - so a project with nothing entered keeps the starter example,
    // and this test would be asserting the refusal rather than the open.
    final p = AppState.instance.startProjectIfNone('open project');
    putHisLoads(p);
    AppState.instance.project = null;
    FootingsProject.resetShared();
    // The default grid is not this project's grid, so the rows that follow can
    // only have come from the open.
    final rowsBefore = FootingsProject.shared.columns.length;
    expect(rowsBefore, isNot(AppState.instance.model.columns.length));
    final before = AppState.instance.revision.value;

    await AppState.instance.openProject(p);

    // What only openProject does, and what a plain assignment did not: the
    // footings are seeded from the model, and the page is told.
    expect(
      FootingsProject.shared.columns.length,
      AppState.instance.model.columns.length,
    );
    expect(AppState.instance.revision.value, greaterThan(before));
  });

  test('removing a project clears it and bumps the revision', () async {
    final p = AppState.instance.startProjectIfNone('remove project');
    await AppState.instance.store.flush(p);
    final before = AppState.instance.revision.value;
    await AppState.instance.deleteProject(p);
    expect(AppState.instance.project, isNull);
    expect(AppState.instance.revision.value, greaterThan(before));
  });

  test('no screen assigns the open project directly', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync().whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        // `== null` is a read and `!= null` is a read; only `= ` writes.
        if (RegExp(r'AppState\.instance\.project\s*=(?!=)')
            .hasMatch(lines[i])) {
          offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'a project is opened by openProject and removed by deleteProject: '
          '${offenders.join(' | ')}',
    );
  });
}
