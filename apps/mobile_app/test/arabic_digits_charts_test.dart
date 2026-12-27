// The charts room's what-if boxes: the two numbers he can type to redraw the
// section. Same rule as the other Arabic-digit tests - ٢٥٠ typed into the real
// field, and the assertion on what the project stored.
//
// Field: What-if section b (charts).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/charts_screen.dart';
import 'package:astruct/charts_design_iso.dart';
import 'package:astruct/project_store.dart';

import 'full_project_fixture.dart';
import 'schedule_materials_fixture.dart';
import 'app_frame.dart';

void main() {
  // The room designs on an isolate; a widget test's clock does not run one.
  setUp(() {
    chartsDesignInline = true;
    resetChartsDesignCacheForTest();
  });
  tearDown(() {
    chartsDesignInline = false;
    resetChartsDesignCacheForTest();
  });

  setUp(installFullProject);
  tearDown(clearFullProject);

  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('charts-arabic');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.project = await AppState.instance.store.create('charts');
    final project = AppState.instance.project!;
    project.setValue('slab', 'fcu', 30);
    project.setValue('slab', 'fy', 400);
    putHisLoads(project);
    AppState.instance.setLanguage('en');
  });

  tearDown(() async {
    AppState.instance.store.dispose();
    if (await tmp.exists()) await tmp.delete(recursive: true);
    AppState.instance.store = ProjectStore();
    AppState.instance.project = null;
  });

  testWidgets('a section typed as ٢٥٠ is stored as 250 mm', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => appSheetScope(context, child),
        home: const ChartsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final label = find.text('b (mm)');
    await tester.scrollUntilVisible(
      label,
      300,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 120,
    );
    await tester.pumpAndSettle();

    final field = find.descendant(
      of: find.ancestor(of: label, matching: find.byType(Column)).first,
      matching: find.byType(TextField),
    );
    await tester.enterText(field.first, '٢٥٠');
    await tester.pump();
    // The field commits on losing focus or on submit; the screen then writes the
    // override and re-designs on a 250 ms timer.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final module = AppState.instance.project!.modules['columns'];
    final widths = <String, Object?>{
      for (final e in (module ?? const <String, Object?>{}).entries)
        if (e.key.endsWith(':b')) e.key: e.value,
    };
    expect(
      widths.values,
      contains(250),
      reason:
          'a section depth typed as ٢٥٠ must be stored as 250 mm; the project '
          'holds $widths',
    );

    // A section can be a half millimetre, and the box takes a fraction.
    await tester.enterText(field.first, '٦٫٥');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final after = <String, Object?>{
      for (final e in (AppState.instance.project!.modules['columns'] ??
              const <String, Object?>{})
          .entries)
        if (e.key.endsWith(':b')) e.key: e.value,
    };
    expect(
      after.values,
      contains(6.5),
      reason: '٦٫٥ mm is six and a half; the project holds $after',
    );
  });
}
