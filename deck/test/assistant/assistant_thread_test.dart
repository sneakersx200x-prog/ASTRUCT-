// The conversation is kept on the project, and a new one starts when he says.
//
// He asks why S1 failed, goes to the drawings to fix it, comes back - and the
// answer he was reading is still there. The questions are what is stored; each
// answer is asked again on open, so a restored reply carries today's numbers and
// not a copy of yesterday's. «محادثة جديدة» empties both, and the empty one is
// written too, so the next open does not bring the old questions back.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/assistant/assistant_screen.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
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

AppState _open({List<String> thread = const <String>[]}) {
  final AppState state = AppState(webFonts: false, isAr: true);
  final Project p = referenceProject(name: 'reference');
  if (thread.isNotEmpty) p.setValue('assistant', 'thread', thread);
  state.openProject(p);
  return state;
}

List<String> _stored(AppState state) =>
    state.project?.strings('assistant', 'thread', const <String>[]) ?? const <String>[];

Future<void> _pump(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: AssistantScreen()),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(_fonts);

  testWidgets('a question is written to the project', (WidgetTester tester) async {
    final AppState state = _open();
    addTearDown(state.dispose);
    await _pump(tester, state);

    expect(_stored(state), isEmpty);
    await tester.enterText(find.byType(TextField).last, 'ليه S1 فشل؟');
    await tester.tap(find.text('اسأل').last);
    await tester.pump(const Duration(milliseconds: 300));

    expect(_stored(state), <String>['ليه S1 فشل؟']);
  });

  testWidgets('the conversation comes back uncomputed, and one tap computes it',
      (WidgetTester tester) async {
    final AppState state = _open(thread: <String>['ليه S1 فشل؟']);
    addTearDown(state.dispose);
    await _pump(tester, state);

    // The question is on the page at once; the answer is one tap away, because
    // fifty stored questions computed on open is the page freezing before it
    // draws.
    expect(find.text('ليه S1 فشل؟'), findsOneWidget);
    expect(find.text('الإجابة لسه مش محسوبة'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('assistant-compute')));
    await tester.pump(const Duration(milliseconds: 300));

    // Computed now, from the app's own rows - not printed from storage.
    expect(find.text('الإجابة لسه مش محسوبة'), findsNothing);
    expect(find.textContaining('S1'), findsWidgets);
    expect(_stored(state), <String>['ليه S1 فشل؟']);
  });

  testWidgets('a new conversation empties the page and the project',
      (WidgetTester tester) async {
    final AppState state = _open(thread: <String>['ليه S1 فشل؟', 'والحديد؟']);
    addTearDown(state.dispose);
    await _pump(tester, state);

    expect(find.byKey(const ValueKey<String>('assistant-new-thread')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('assistant-new-thread')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('ليه S1 فشل؟'), findsNothing);
    expect(_stored(state), isEmpty);
    // The opening line is the first message again, not a blank page.
    expect(find.text('المساعد'), findsOneWidget);
  });
}
