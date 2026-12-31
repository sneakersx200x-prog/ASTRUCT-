// The minimum steel on the slab page, and the sentence that says which of the
// two governed.
//
// The page used to print the floor alone: 210 mm2/m beside a steel of 361, and
// the reader compared them himself. The row now comes from `slabMinSteelRow`,
// the same builder the verification tab uses, so the page prints the floor, the
// steel, and the sentence - and the tab cannot say a different thing about the
// same panel.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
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

  testWidgets('the page prints the floor, the steel, and who governed',
      (WidgetTester tester) async {
    final _MemoryFiles files = _MemoryFiles();
    final AppState app = AppState(webFonts: false, store: ProjectStore(files: files))
      ..isAr = true;
    final (Project project, SaveResult saved) = await app.createProject(
      'قياس',
      xSpans: const <double>[4, 4],
      ySpans: const <double>[5, 5],
      floors: 3,
      storeyHeightM: 3.0,
      columnSideM: 0.5,
      beamWidthM: 0.25,
      slabThicknessM: 0.14,
    );
    expect(saved.ok, isTrue);
    project.setValue('slab', 'type', 0.0);
    project.setValue('slab', 'thickness', 140.0);
    project.setValue('slab', 'spanM', 4.0);
    project.setValue('slab', 'otherSpanM', 5.0);
    project.setValue('slab', 'wu', 12.0);
    project.setValue('slab', 'wLive', 3.0);
    project.setValue('slab', 'fcu', 30.0);
    project.setValue('slab', 'fy', 400.0);
    project.setValue('slab', 'barDia', 12.0);
    project.setValue('slab', 'shortContinuity', 0.0);
    project.setValue('slab', 'longContinuity', 0.0);
    project.setValue('cover', 'slab', 20.0);
    project.setValue('loads', 'gConc', 25.0);
    project.setValue('loads', 'finishes', 1.995);
    project.setValue('loads', 'plaster', 0.4);
    project.setValue('loads', 'partitions', 1.0);
    project.setValue('loads', 'extra', 0.0);
    project.setValue('loads', 'live', 3.0);
    project.setValue('loads', 'roofLive', 1.0);
    project.setValue('loads', 'roofFinishes', 1.5);

    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: Scaffold(
          body: SlabScreen(
            project: project,
            save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 30)),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final List<String> texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text w) => w.data ?? w.textSpan?.toPlainText() ?? '')
        .toList();

    // The row: the floor on the required side, the steel on the available side.
    expect(
      texts.any((String t) => t.contains('210') && t.contains('/') && t.contains('361')),
      isTrue,
      reason: 'the page has to print the floor and the steel it is compared '
          'with: ${texts.where((String t) => t.contains('210')).join(" | ")}',
    );
    // And the sentence that says which of the two decided the steel.
    expect(
      texts.any((String t) => t.contains('زيادة على الحد الأدنى')),
      isTrue,
      reason: 'the page has to say the steel is above the floor, not leave the '
          'reader to compare the two numbers: ${texts.where((String t) => t.contains("الحد الأدنى")).join(" | ")}',
    );
    expect(
      texts.where((String t) => t == 'الحد الأدنى للحديد').length,
      1,
      reason: 'one row for the minimum steel, not the page\'s own copy beside '
          'the tab\'s',
    );
  });
}
