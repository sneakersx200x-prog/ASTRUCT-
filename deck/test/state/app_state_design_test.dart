// The app state's design pass: one getter, and the two ways a project is not
// ready for it.
//
// `design` is the single call that runs slabs -> schedule -> columns, footings
// -> the bill. It is null exactly where the model is null (no geometry), and
// when a building does exist but the design is short of something, the design
// comes back with the shortfall in `gaps` and a null board - never an exception,
// and never a bill with a silent zero in it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

void main() {
  late Directory dir;
  late IoProjectFiles files;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('astruct-design-test');
    files = IoProjectFiles(dir);
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Future<AppState> withProject({required bool geometry, bool grades = false}) async {
    final AppState app = AppState(store: ProjectStore(files: files));
    final (Project p, _) = await app.createProject('Design');
    if (geometry) {
      p.setValue('model', 'xSpans', <double>[4]);
      p.setValue('model', 'ySpans', <double>[5]);
      p.setValue('model', 'floors', 2);
      p.setValue('model', 'storeyHeights', <double>[3.0, 3.0]);
      p.setValue('model', 'columnSideM', 0.4);
      p.setValue('model', 'beamWidthM', 0.25);
      p.setValue('model', 'slabThicknessM', 0.15);
    }
    if (grades) {
      p.setValue('slab', 'fcu', 30);
      p.setValue('slab', 'fy', 400);
      p.setValue('cover', 'slab', 25);
    }
    app.openProject(p);
    return app;
  }

  test('a project with no geometry has no design, and the gaps say why', () async {
    final AppState app = await withProject(geometry: false);
    expect(app.modelGaps, isNotEmpty);
    // Null, not a design built on a default building - and not a throw.
    expect(app.design, isNull);
  });

  test('a building with no grades designs nothing, in words and not by throwing',
      () async {
    final AppState app = await withProject(geometry: true);
    expect(app.model, isNotNull, reason: 'the geometry is there');
    final design = app.design;
    expect(design, isNotNull);
    expect(design!.gaps, isNotEmpty);
    expect(design.gaps.join(' '), contains('f_cu'));
    expect(design.board, isNull, reason: 'no bill from a design that stopped');
    expect(design.complete, isFalse);
    // The marks are empty because no panel was designed, not because the steel
    // weighed nothing.
    expect(design.schedule.slabMarks, isEmpty);
  });

  test('the design runs on the project it belongs to, not on the app defaults',
      () async {
    final AppState app = await withProject(geometry: true, grades: true);
    final design = app.design!;
    // The model now carries the project's inputs, so the slab cover the design
    // reads is the one the project holds rather than an empty input.
    expect(app.model!.inputs.project, isNotNull);
    expect(app.model!.inputs.project!.id, app.project!.id);
    // A panel is designed or refused with a reason - either way, not silence.
    expect(design.panels.missing, isEmpty);
  });
}
