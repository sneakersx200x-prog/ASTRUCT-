import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _loadFonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

Widget _app(AppState s) => AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const PlanEditorScreen(),
      ),
    );

Future<AppState> _open(WidgetTester t) async {
  useLanguageForSession('ar');
  final AppState app = AppState(webFonts: false)
    ..isAr = true
    ..openProject(Project(name: 'جديد'));
  addTearDown(app.dispose);
  t.view.devicePixelRatio = 1.0;
  t.view.physicalSize = const Size(360, 780);
  addTearDown(t.view.reset);
  await t.pumpWidget(_app(app));
  await t.pumpAndSettle();
  return app;
}

void main() {
  setUpAll(_loadFonts);
  tearDown(() => PlanEditorScreen.debugThrowOnBuild = null);

  // The page went silent on his phone: a drag, a lift, and nothing - no wall,
  // no message, and no second try. Silence is the one answer that leaves him
  // with nothing to send back, so a throw in the build is caught here and
  // shown where he is looking, with the file and line it came from.
  testWidgets('a throw in the build says so on the page, with the line', (
    WidgetTester t,
  ) async {
    await _open(t);
    expect(find.text(tr('the drawing page stopped')), findsNothing,
        reason: 'the page is healthy until something throws');

    PlanEditorScreen.debugThrowOnBuild = () => throw StateError('boom on the sheet');
    // Any rebuild reaches the hook: the pen is the nearest thing that rebuilds
    // the page without changing what the test is about.
    await t.tap(find.byTooltip(tr('Pick the pen up: drag on the sheet to draw a wall')));
    await t.pump();

    expect(find.text(tr('the drawing page stopped')), findsOneWidget,
        reason: 'a page that cannot build must say so, not keep the last frame');
    expect(find.textContaining('boom on the sheet'), findsWidgets,
        reason: 'the words of the throw, not a summary of them');
    expect(find.textContaining('plan_editor_screen.dart'), findsWidgets,
        reason: 'the file it came from is the part that makes it fixable');
  });

  // The formatter is what puts the file and line in the bar, and a stack from
  // this app always names one. A guard that cannot fail is not a guard, so the
  // trace here is a real one: thrown and caught in this test.
  test('the frame names the file and the line', () {
    String text = '';
    try {
      throw StateError('naming');
    } catch (e, s) {
      text = planFaultText('drawWall', e, s);
    }
    expect(text, contains('drawWall:'));
    expect(text, contains('.dart:'));
    expect(RegExp(r'\.dart:\d+').hasMatch(text), isTrue,
        reason: 'a file without a line is half an answer: $text');
  });
}
