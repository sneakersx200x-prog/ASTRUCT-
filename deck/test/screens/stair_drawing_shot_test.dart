// The stair, drawn on its own page: the bay marked in the card, the cover the
// project typed, and the plan and section the engine draws from them.
//
//   flutter test test/screens/stair_drawing_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/../shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _fonts() async {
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

Project _project() => Project(
  name: 'سلم',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
    },
    'stair': <String, dynamic>{'landingSupport': 'beam'},
    'cover': <String, dynamic>{'slab': 20.0},
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
  },
);

void main() {
  setUpAll(_fonts);

  testWidgets('the stair draws its plan and its section', (WidgetTester tester) async {
    useLanguageForSession('ar');
    tester.view.physicalSize = const Size(720, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final AppState state = AppState(webFonts: false)..isAr = true;
    addTearDown(state.dispose);
    state
      ..openProject(_project())
      ..navId = 'stair';
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const AppShell(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    // The bay, marked in the card the way the reader marks it.
    await tester.tap(find.byKey(const ValueKey<String>('stair-bay-0-0')));
    await tester.pump(const Duration(milliseconds: 500));

    // The drawing, scrolled to: the page is a list and the drawing is under the
    // cards that carry its numbers.
    await tester.dragUntilVisible(
      find.text(tr('The stair, drawn')),
      find.byType(ListView),
      const Offset(0, -240),
    );
    await tester.pump(const Duration(milliseconds: 300));
    // ignore: avoid_print
    print('painters with a painter: ${find.byType(CustomPaint).evaluate().where((Element e) => (e.widget as CustomPaint).painter != null).length}');
    await expectLater(
      find.byType(AppShell),
      matchesGoldenFile('goldens/stair_drawn_360.png'),
    );
    clearLanguageOverride();
  });
}
