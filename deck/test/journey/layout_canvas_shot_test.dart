// The `layout` row of the sidebar, held to what a picture can settle: it opens
// the plan canvas, and the canvas paints.
//
// The route is asserted, not assumed: `screenFor('layout')` is what the shell
// builds when the row is tapped. Then the page is rendered on a surface tall
// enough for the whole of it and captured, because "Flutter can paint in a test
// binding" and "a person opening this row sees a canvas" are two different
// claims and only the second one is the product.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/plan_editor/plan_source.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/shell/routes.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};
  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async => held[name] = contents;
}

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  testWidgets('the layout row opens the plan canvas, and the canvas paints',
      (WidgetTester tester) async {
    final Widget page = screenFor('layout')!;
    expect(page, isA<PlanEditorScreen>(),
        reason: 'the layout row does not open the plan editor');

    final Project project = Project(name: 'لوحة')
      ..setValue('model', 'xSpans', <double>[4, 4])
      ..setValue('model', 'ySpans', <double>[5, 5])
      ..setValue('model', 'floors', 3)
      ..setValue('model', 'storeyHeights', <double>[3.0, 3.0, 3.0]);
    // A square room, 4 by 4 m, with a door in its south wall. The rows are
    // written here with the same `wallRow` the plan editor writes them with:
    // this is a plan made in the test, not a saved plan opened from a file.
    project.setValue('walls', 'rows', <Map<String, dynamic>>[
      wallRow(id: 'W1', a: const Offset(0, 0), b: const Offset(4, 0)),
      wallRow(id: 'W2', a: const Offset(4, 0), b: const Offset(4, 4)),
      wallRow(id: 'W3', a: const Offset(4, 4), b: const Offset(0, 4)),
      wallRow(id: 'W4', a: const Offset(0, 4), b: const Offset(0, 0)),
    ]);
    project.setValue('walls', 'openings', <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'D1',
        'wallId': 'W1',
        'from': 1.5,
        'width': 0.9,
        'height': 2.1,
        'sill': 0.0,
        'kind': 'door',
      },
    ]);
    final AppState app = AppState(
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    )..isAr = true;
    app.openProject(project);

    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Scaffold(body: PlanEditorScreen()),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    final int canvases = find.byType(PlanCanvas).evaluate().length;
    final Iterable<CustomPaint> drawn = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .where((CustomPaint p) => p.painter != null);
    final int texts = find.byType(Text).evaluate().length;
    // ignore: avoid_print
    print('LAYOUT canvases=$canvases painters=${drawn.length} texts=$texts');
    expect(canvases, greaterThan(0),
        reason: 'the layout page has no PlanCanvas in its tree at all');
    expect(drawn, isNotEmpty, reason: 'the layout page paints nothing');

    // What this golden settles, and what it does not: every icon in it is
    // drawn as an empty square, because no icon font is loaded in this test.
    // So a green run here means the icons are the same number in the same
    // places - it does not mean their shapes are right. A guard that is read
    // for more than it measures is worse than no guard.
    await expectLater(find.byType(PlanCanvas),
        matchesGoldenFile('goldens/layout_canvas.png'));
  });
}
