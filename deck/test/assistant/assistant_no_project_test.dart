@Tags(<String>['golden'])
library;

// The assistant with nothing open.
//
// The page builds its index on the first build, and the index reads the app's
// check rows. With no project there are none - and the page that answers «مفيش
// مشروع مفتوح» is the page, not a crash: `checksForModel` asserted a bracing cap
// that a project without a bracing answer does not have, and the assertion threw
// while the assistant was building. This test opens the screen the way the route
// does and proves it builds.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/state/project_store.dart';

Future<void> _fonts() async {
  for (final MapEntry<String, String> e in <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'MaterialIcons':
        'test/fixtures/fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader loader = FontLoader(e.key);
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
  }
}

void main() {
  setUpAll(_fonts);

  // The page prints when it saved, so a picture taken on the wall clock is a
  // baseline that fails a minute later. The clock is frozen the way the other
  // shot tests freeze it, and the golden is taken once on it.
  setUp(() => saveClock = () => DateTime(2026, 1, 1, 9, 0));
  tearDown(() => saveClock = DateTime.now);

  testWidgets('the assistant opens with no project open, Arabic',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState state = AppState(webFonts: false, isAr: true)..navId = 'assistant';
    addTearDown(state.dispose);
    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: AppShell(),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));

    expect(t.takeException(), isNull, reason: 'the page threw while building');
    expect(find.text('مفيش مشروع مفتوح'), findsWidgets);
    await expectLater(
      find.byType(AppShell),
      matchesGoldenFile('goldens/assistant_no_project_ar.png'),
    );
  });

  // The second state: a project is open and the building model is not, because
  // a number the model is built from was never entered. The page is the page,
  // and the answer names what it waits for - the same sentence the project's
  // own card prints.
  testWidgets('the assistant opens with a project and no model, Arabic',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState state = AppState(webFonts: false, isAr: true)..navId = 'assistant';
    addTearDown(state.dispose);
    // The app's own reference building with the slab's thickness taken out:
    // the model is built from that number, and `AppState.model` is null without
    // it - no default, by design.
    final Project p = referenceProject(name: 'مشروع من غير سمك');
    p.modules['model']?.remove('slabThicknessM');
    state.openProject(p);
    expect(state.model, isNull, reason: 'the fixture must have no model');
    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: AppShell(),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull, reason: 'the page threw while building');
    expect(find.text('مفيش مشروع مفتوح'), findsNothing);
    await expectLater(
      find.byType(AppShell),
      matchesGoldenFile('goldens/assistant_no_model_ar.png'),
    );
  });
}
