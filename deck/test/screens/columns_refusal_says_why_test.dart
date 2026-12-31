// The checks card on the columns page, read off the screen it draws.
//
// The card had one sentence for every empty group list: "the grades are not
// stated". Measured on a project whose grades were entered (the reader returns
// fcu 30, fy 420, complete true) and whose column design was refused for the
// exposure section, the card still said the grades were missing - a wrong
// sentence about a right number. What the design is missing is the sentence.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/census_project.dart';

Future<AppState> _open(WidgetTester t, String folder) async {
  final Directory dir = Directory(folder);
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  dir.createSync(recursive: true);
  final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
  final AppState state = AppState(
      isAr: true, themeMode: ThemeMode.light, webFonts: false, store: store);
  addTearDown(state.dispose);
  await t.runAsync(() async {
    await censusProject(state, store: store, withWall: true);
  });
  t.view.physicalSize = const Size(360, 2000);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) => Directionality(
        textDirection: TextDirection.rtl,
        child: w ?? const SizedBox.shrink(),
      ),
      home: const AppShell(),
    ),
  ));
  await t.pump(const Duration(milliseconds: 400));
  state.setNav('columns');
  await t.pump();
  await t.pump(const Duration(milliseconds: 600));
  final Finder mode = find.text('عندي مقطع');
  if (mode.evaluate().isNotEmpty) {
    await t.tap(mode.first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }
  return state;
}

List<String> _texts(WidgetTester t) => find
    .descendant(of: find.byType(AppShell), matching: find.byType(Text))
    .evaluate()
    .map((Element e) => (e.widget as Text).data ?? '')
    .where((String s) => s.trim().isNotEmpty)
    .toList();

void main() {
  testWidgets('a refused column card names the field, not the grades', (WidgetTester t) async {
    final AppState state = await _open(t, '/tmp/columns-refusal-projects');
    // The grades are in the project and the reader sees them: the sentence
    // below cannot be about them.
    final MaterialsReadiness g =
        materialsReadiness(ProjectInputs(project: state.project!));
    expect(g.complete, isTrue, reason: 'fcu ${g.fcu} fy ${g.fy}');
    final List<String> texts = _texts(t);
    expect(
      texts.any((String s) => s.contains('مفيش تصميم: الرتب مش معلنة')),
      isFalse,
      reason: 'the grades are stated: ${g.fcu} / ${g.fy}',
    );
    expect(
      texts.any((String s) => s.contains('4-13')),
      isTrue,
      reason: 'the card names the field the design is missing: $texts',
    );
  });
}
