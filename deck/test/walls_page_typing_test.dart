// Does the walls page respond to typing?
//
// The inventory says a screen "responds" when a number typed into it reaches the
// project. A page that prints its numbers and cannot take one is a page that
// reads and does not write, and on a design tool that is the difference between
// a report and a tool.
//
// This drives the page the way a hand does: tap the row, type into the field the
// row opens, press Save, and read the project afterwards.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/walls/walls_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/theme/tokens.dart';

import 'support/census_project.dart';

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
    if (e.key == 'Roboto') {
      final File ar = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
      if (ar.existsSync()) {
        l.addFont(
            Future<ByteData>.value(ByteData.sublistView(ar.readAsBytesSync())));
      }
    }
    await l.load();
  }
}

void main() {
  setUpAll(_fonts);

  testWidgets('a number typed into the walls page reaches the project', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(360, 3000);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final Directory dir = Directory('/tmp/walls_typing');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState state = AppState(
        isAr: true, themeMode: ThemeMode.light, webFonts: false, store: store);
    addTearDown(state.dispose);
    late Project project;
    await t.runAsync(() async {
      project = await censusProject(
          state, store: store, withWall: true, withCover: true);
    });

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const Scaffold(body: WallsScreen()),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));
    for (int i = 0; i < 4; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 20));
    }

    // The clear distance between the wall's horizontal supports: the row the
    // page prints as Lf, and the one the slenderness check reads.
    final Finder row = find.textContaining('Lf').first;
    expect(row, findsOneWidget, reason: 'the page did not draw the Lf row');
    await t.tap(row);
    await t.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget,
        reason: 'tapping the row did not open a field to type into');
    await t.enterText(find.byType(TextField), '3200');
    await t.pump();
    await t.tap(find.text('حفظ'));
    await t.pumpAndSettle();

    // Read back from the project, not from the screen: a page that redraws its
    // own number without writing it has not taken anything.
    final Object? written =
        ((project.modules['walls']?['design'] as Map?)?['W1'] as Map?)?['lf'];
    expect(written, 3200.0,
        reason: 'the number was typed and the project did not take it');

    // The load rows write through a second path (`_edit`, the wall's loads),
    // and that one is not driven here: the row's label is inside a card whose
    // tap target is the value and not the words, and a test that taps the
    // wrong widget proves nothing either way. Named, not claimed.
  });
}
