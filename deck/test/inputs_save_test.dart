// The inputs screen saves what he types, and shows what was saved.
//
// A screen that displays the right number and does not keep it is the defect he
// reported five times about the slab thickness, so this goes end to end: a
// project is created in a folder on disk, the screen is given it, a value is
// typed into a field the way his Arabic keyboard types it, and a second store
// opened on the same folder has to read that value back.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/project_store.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

ProjectInputs _inputsFor(Project p) => ProjectInputs(
      project: p,
      beamWidthMm: p.number('beam', 'width', 250),
      columnLeastDimensionMm: p.number('cover', 'columnLeast', 300),
    );

Widget _screen(ProjectInputs i) {
  // The label comes from the dictionary now, so the test says which language it
  // expects to read: the screen used to print an Arabic label whatever the
  // language was, which is the defect the key table fixed.
  final AppState state = AppState(isAr: true, webFonts: false);
  return AppScope(
    state: state,
    child: Builder(
      builder: (BuildContext context) {
        final AppState s = AppScope.of(context);
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(body: InputsScreen(inputs: i)),
        );
      },
    ),
  );
}

void main() {
  late Directory root;
  late ProjectStore store;
  late Project project;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('astruct_inputs');
    store = ProjectStore(root: root);
    project = await store.create('مشروع الاختبار');
    project.setValue('cover', 'slab', 20);
    project.setValue('cover', 'beam', 25);
    project.setValue('cover', 'column', 25);
    project.setValue('cover', 'footing', 50);
    project.setValue('cover', 'fireHours', 2);
    project.setValue('cover', 'aggregateSize', 20);
    project.setValue('cover', 'aggregate', 'carbonate');
    project.setValue('cover', 'exposure', 'carbonation');
    project.setValue('cover', 'slabThickness', 140);
    project.setValue('beam', 'width', 250);
    project.setValue('cover', 'columnLeast', 300);
    await store.save(project);
  });

  tearDown(() async {
    store.dispose();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('a value written through the store comes back from a second store', () async {
    project.setValue('cover', 'slab', 30);
    await store.save(project);

    final ProjectStore second = ProjectStore(root: root);
    final List<Project> read = await second.list();
    second.dispose();

    expect(read, hasLength(1));
    expect(read.first.value<num>('cover', 'slab'), 30);
  });

  testWidgets('typing Arabic-Indic digits reaches the project and the file',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_screen(_inputsFor(project)));
    await tester.pumpAndSettle();

    // The field for the slab cover, found by the label above it.
    final Finder slabField = find.byType(TextField).first;
    expect(find.text('غطاء البلاطة'), findsOneWidget);

    // ٣٠ - what his keyboard types for thirty.
    await tester.enterText(slabField, '٣٠');
    await tester.pumpAndSettle();

    expect(project.value<num>('cover', 'slab'), 30,
        reason: 'the typed number should land in the project');

    // The debounced write is 400 ms; wait past it, then read the file back.
    await tester.pump(const Duration(milliseconds: 600));
    // Real file I/O runs outside the fake clock. Awaiting it inside the widget
    // test's zone never completes, and the test hangs instead of failing: this
    // is what looked like the screen not settling in Arabic. It settled; the
    // file write was waiting for a clock that was not moving.
    late List<Project> read;
    await tester.runAsync(() async {
      await store.flush(project);
      final ProjectStore second = ProjectStore(root: root);
      read = await second.list();
      second.dispose();
    });

    expect(read.first.value<num>('cover', 'slab'), 30,
        reason: 'the number should be in the file, not only in memory');
  });
}
