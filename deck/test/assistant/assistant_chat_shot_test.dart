@Tags(<String>['golden'])
library;

// The assistant as a phone draws it, in the conversation the user asked for:
// his question, the answer under it, and the follow-up read against the same
// element. 360 x 780 logical pixels, the size the screens test uses.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _fonts() async {
  for (final MapEntry<String, String> e in <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'MaterialIcons':
        '/tmp/tc/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader loader = FontLoader(e.key);
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
  }
}

Future<void> _open(WidgetTester tester, {required bool arabic}) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final AppState state = AppState(webFonts: false, isAr: arabic)..navId = 'assistant';
  addTearDown(state.dispose);
  // The bracing the columns are checked on: cl 6-4-2's claim. The app will not
  // assume it, and a building that has not answered carries one row saying the
  // columns are not checked - which is the right page, and not the one this
  // picture is of.
  final Project project = referenceProject(name: 'reference')
    ..setValue('model', 'columnBraceX', 1)
    ..setValue('model', 'columnBraceY', 1);
  for (final String k in <String>[
    'braceConditionWalls',
    'braceConditionSymmetric',
    'braceConditionNoLargeOpenings',
    'braceConditionNoSuddenStiffness',
    'braceConditionUniformLoads',
  ]) {
    project.setValue('model', k, true);
  }
  state.openProject(project);
  await tester.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: arabic, webFonts: false),
      debugShowCheckedModeBanner: false,
      // The direction the app itself sets (`lib/app.dart`): an Arabic screen
      // laid out left to right is not the screen he is looking at, and a
      // screenshot that gets this wrong sends the reader hunting for bidi
      // defects the app does not have.
      home: Directionality(
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
        child: const AppShell(),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _ask(WidgetTester tester, String question, String label) async {
  await tester.enterText(find.byType(TextField).last, question);
  await tester.tap(find.text(label).last);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(_fonts);

  testWidgets('assistant conversation, phone, English', (WidgetTester tester) async {
    await _open(tester, arabic: false);
    await _ask(tester, 'why did S1 fail?', 'Ask');
    await _ask(tester, 'and the steel?', 'Ask');
    await expectLater(find.byType(AppShell),
        matchesGoldenFile('goldens/assistant_chat_en.png'));
  });

  testWidgets('assistant conversation, phone, Arabic', (WidgetTester tester) async {
    await _open(tester, arabic: true);
    await _ask(tester, 'ليه S1 فشل؟', 'اسأل');
    await _ask(tester, 'والحديد؟', 'اسأل');
    await expectLater(find.byType(AppShell),
        matchesGoldenFile('goldens/assistant_chat_ar.png'));
  });

  testWidgets('a correction asks before it writes, phone, Arabic',
      (WidgetTester tester) async {
    await _open(tester, arabic: true);
    await _ask(tester, 'ليه S1 فشل؟', 'اسأل');
    await _ask(tester, 'لأ، البلاطة 180', 'اسأل');
    await expectLater(find.byType(AppShell),
        matchesGoldenFile('goldens/assistant_correction_ar.png'));
  });

  testWidgets('the conversation before the first question, phone, Arabic',
      (WidgetTester tester) async {
    await _open(tester, arabic: true);
    await expectLater(find.byType(AppShell),
        matchesGoldenFile('goldens/assistant_opening_ar.png'));
  });
}
