// Correcting a number by talking to it.
//
// «لأ، البلاطة ١٨٠» is not a question and it is not a command: the assistant
// reads it, says what would change, and waits. The write happens on the
// confirm, through the writer the input screens use, and the value is the only
// thing that changes - no engine is edited, nothing is written on the way.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/assistant/assistant_answer.dart';
import 'package:astruct/assistant/assistant_index.dart';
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

AppState _open() {
  final AppState state = AppState(webFonts: false, isAr: true)..navId = 'assistant';
  state.openProject(referenceProject(name: 'reference'));
  return state;
}

double? _thickness(AppState state) =>
    state.project?.maybeNumber('model', 'slabThicknessM');

void main() {
  setUpAll(_fonts);

  test('a correction proposes, and the project keeps its value', () {
    final AppState state = _open();
    addTearDown(state.dispose);
    final AssistantIndex index = AssistantIndex.build(state);
    final double? before = _thickness(state);
    expect(before, isNotNull);

    final AssistantReply reply =
        askInContext(index, 'لأ، البلاطة 180', arabic: true);

    expect(reply.answer.proposal, isNotNull);
    expect(reply.answer.proposal!.module, 'model');
    expect(reply.answer.proposal!.key, 'slabThicknessM');
    // 180 mm is what he said; the project stores metres.
    expect(reply.answer.proposal!.value, closeTo(0.18, 1e-9));
    expect(reply.answer.text, contains('180'));
    // Nothing was written by answering.
    expect(_thickness(state), before);
  });

  test('the assistant does not write a field it does not know', () {
    final AppState state = _open();
    addTearDown(state.dispose);
    final AssistantIndex index = AssistantIndex.build(state);
    final AssistantReply reply =
        askInContext(index, 'الحمل 3', arabic: true);
    expect(reply.answer.proposal, isNull);
    expect(reply.answer.found, isFalse);
    expect(reply.answer.text, contains('حمل'));
  });

  test('a number outside the believable range is refused, not proposed', () {
    final AppState state = _open();
    addTearDown(state.dispose);
    final AssistantIndex index = AssistantIndex.build(state);
    final double? before = _thickness(state);
    final AssistantReply reply =
        askInContext(index, 'سماكة البلاطة 1800', arabic: true);
    expect(reply.answer.proposal, isNull);
    expect(reply.answer.found, isFalse);
    expect(_thickness(state), before);
  });

  testWidgets('the write happens on the confirm, through the app writer',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final AppState state = _open();
    addTearDown(state.dispose);
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: const AppShell(),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextField).last, 'لأ، البلاطة 180');
    await tester.tap(find.text('اسأل').last);
    await tester.pump(const Duration(milliseconds: 300));

    // The proposal is on the page and the project has not moved.
    expect(find.text('تحديث'), findsOneWidget);
    expect(_thickness(state), closeTo(0.14, 1e-9));

    await tester.tap(find.text('تحديث'));
    await tester.pump(const Duration(milliseconds: 300));

    // The value is the one the app's own input screen would have written, and
    // the buttons are gone.
    expect(_thickness(state), closeTo(0.18, 1e-9));
    expect(state.project!.value<num>('model', kModelSlabThicknessKey),
        closeTo(0.18, 1e-9));
    expect(find.text('تحديث'), findsNothing);
  });

  testWidgets('saying no writes nothing', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final AppState state = _open();
    addTearDown(state.dispose);
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: const AppShell(),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).last, 'لأ، البلاطة 180');
    await tester.tap(find.text('اسأل').last);
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('لأ'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(_thickness(state), closeTo(0.14, 1e-9));
    expect(find.text('تحديث'), findsNothing);
  });
}
