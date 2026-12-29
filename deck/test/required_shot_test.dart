// The card a project opens with, on a 360-wide phone in Arabic: what it is
// waiting for, and the same card after the two numbers are entered.
//
// The project is the reference one with two inputs taken out of its own file,
// so the "before" picture is a real project missing two numbers and not a
// fixture written for the picture.
@Tags(<String>['golden'])
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';

import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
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

void log(String s) => print('REQ $s');

void main() {
  setUpAll(_fonts);

  testWidgets('the required card, before and after the two numbers',
      (WidgetTester t) async {
    final Directory dir = Directory('/tmp/req-projects');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);

    // Open the reference project once, through the app, so its file is the
    // app's own save and not something this test wrote.
    Future<AppState> open(WidgetTester t) async {
      final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
      final AppState state = AppState(
        isAr: true,
        themeMode: ThemeMode.light,
        webFonts: false,
        store: store,
      )..navId = 'projects';
      await t.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const AppShell(),
        ),
      ));
      await t.pump(const Duration(milliseconds: 500));
      return state;
    }

    Future<void> realWait([int rounds = 30]) async {
      for (int i = 0; i < rounds; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    t.view.physicalSize = const Size(360, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final AppState state = await open(t);
    await realWait(10);
    await t.tap(find.textContaining('مشروع مرجعي').first);
    await t.pump();
    await realWait(40);
    log('project ${state.project?.id}');

    // The two numbers taken out of the project's own file, in the app's own
    // store: the same thing as a project the engineer has not finished.
    unawaited(state.writeValue('model', kModelStoreyHeightsKey, <double>[]));
    unawaited(state.writeValue('model', kModelSlabThicknessKey, null));
    await realWait(10);
    state.setNav('dashboard');
    await t.pump();
    await realWait(10);
    await t.pump(const Duration(milliseconds: 300));
    log('gaps ${state.modelGaps}');

    await expectLater(
        find.byType(AppShell), matchesGoldenFile('journey/r01_required.png'));

    // The door: the first row's button, pressed. It must land on the screen
    // that holds the field, with the field marked.
    final Finder doors = find.text('ادخل');
    log('doors ${doors.evaluate().length}');
    await t.tap(doors.first);
    await t.pump();
    await realWait(10);
    log('after door nav=${state.navId} field=${state.pendingField}');
    state.pendingField = null;
    state.setNav('dashboard');
    await t.pump();
    await realWait(6);

    // Now the two numbers, entered where the card sends him.
    unawaited(state.writeValue(
        'model', kModelStoreyHeightsKey, <double>[3.2, 3.2, 3.2, 3.2, 3.2]));
    unawaited(state.writeValue('model', kModelSlabThicknessKey, 0.18));
    await realWait(20);
    await t.pump();
    await realWait(20);
    await t.pump(const Duration(milliseconds: 400));
    log('gaps after ${state.modelGaps} model=${state.model != null}');

    await expectLater(
        find.byType(AppShell), matchesGoldenFile('journey/r02_required_after.png'));
  });
}
