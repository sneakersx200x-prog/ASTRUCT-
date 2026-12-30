// The drawing page after the pen change: a drag moves the sheet, and the pen
// is picked up by a double tap - which the sheet says on itself.
//
//   flutter test test/screens/plan_armed_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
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
    await l.load();
  }
}

Widget _app(AppState state) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: const Scaffold(body: PlanEditorScreen()),
  ),
);

Project _project() => Project(
  name: 'رسمة',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.1, 3.1],
    },
  },
);

void main() {
  setUpAll(_loadFonts);

  testWidgets('the pen is down, and the sheet says so', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 2.0;
    tester.view.physicalSize = const Size(720, 1600);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    final Rect canvas = tester.getRect(find.byType(PlanCanvas));
    final Offset empty = canvas.topLeft + const Offset(18, 18);
    await tester.tapAt(empty);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(empty);
    await tester.pumpAndSettle();

    // A wall drawn with the pen down: two taps, and the row is in the project.
    await tester.tapAt(canvas.center);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(canvas.center + const Offset(130, 0));
    await tester.pumpAndSettle();

    final List<dynamic> rows =
        (state.project!.modules['walls']?['rows'] as List<dynamic>?) ?? <dynamic>[];
    expect(rows, hasLength(1), reason: 'the wall is a row, not a drawing on glass');

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_armed_360.png'),
    );
  });

  testWidgets('the first screen: a bare sheet, and one line that says how to start', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 2.0;
    tester.view.physicalSize = const Size(720, 1600);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
    await tester.pumpWidget(_app(state));
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(PlanEditorScreen),
      matchesGoldenFile('goldens/plan_first_screen_360.png'),
    );
  });
}
