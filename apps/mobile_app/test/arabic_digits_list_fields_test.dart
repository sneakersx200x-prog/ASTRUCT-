// The boxes that hold a list of numbers rather than one number.
//
// The mark that sits inside a number (٬, thousands) and the marks that separate
// one value from the next (, and ؛ and a space) are different characters. Read
// as the same one, ١٢٬٥٠٠ in the spans box became twelve and five hundred - one
// span of 12 m and one of 500 m on a building nobody drew.
//
// Fields: Spans x (new project), Spans y (new project).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/new_project_screen.dart';
import 'package:astruct/project_store.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('astruct-list-fields');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.project = null;
    AppState.instance.setLanguage('en');
  });

  tearDown(() async {
    AppState.instance.store.dispose();
    if (await tmp.exists()) await tmp.delete(recursive: true);
    AppState.instance.store = ProjectStore();
    AppState.instance.project = null;
  });

  testWidgets('a span typed as ١٢٬٥٠٠ is one span, and ٥,٦ is two', (
    tester,
  ) async {
    await tester.runAsync(() => AppState.instance.ensureLoaded());
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: NewProjectScreen(store: AppState.instance.store)),
    );
    await tester.pump();

    Finder fieldWithText(String t) => find.byWidgetPredicate(
      (w) => w is TextField && w.controller?.text == t,
      description: 'a field showing "$t"',
    );

    await tester.enterText(find.byType(TextField).first, 'مشروع الألوف');
    await tester.pump();
    await tester.enterText(fieldWithText('5, 5, 5'), '١٢٬٥٠٠');
    await tester.pump();
    await tester.enterText(fieldWithText('6, 6'), '٥,٦');
    await tester.pump();

    final button = find.text('Create the project');
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump();
    }

    Project? found;
    for (var i = 0; i < 20 && found == null; i++) {
      final list = (await tester.runAsync(
        () => AppState.instance.store.list(),
      ))!;
      for (final p in list) {
        if (p.name == 'مشروع الألوف' &&
            p.numbers('model', 'xSpans', const []).isNotEmpty) {
          found = p;
        }
      }
      if (found == null) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
    }

    expect(found, isNotNull, reason: 'the project is created and stored');
    final created = found!;
    expect(
      created.numbers('model', 'xSpans', const []),
      [12500.0],
      reason: '١٢٬٥٠٠ is one span of twelve thousand five hundred',
    );
    expect(
      created.numbers('model', 'ySpans', const []),
      [5.0, 6.0],
      reason: 'a comma separates two spans',
    );
  });
}
