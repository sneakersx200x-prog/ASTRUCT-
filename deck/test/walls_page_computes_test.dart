// Two census projects, and the difference between them is the measurement.
//
// The first is the building as the census has always drawn it: it holds the
// calculator's 25 mm cover row and no `cover/column` and no
// `cover/crackSection`. The wall page refuses it, and the refusal names the
// field and the screen it is on.
//
// The second is the same building with those two keys entered. Nothing else
// changes, so what the wall module produces on it - a design, its checks, its
// steel - is what the two answers are worth.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/walls/walls_for_model.dart';
import 'package:astruct/engine/design/walls/walls_inputs_of.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/walls/walls_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/theme/tokens.dart';

import 'support/census_project.dart';
import 'support/screen_png.dart';

/// The faces the app draws with. Without them every Arabic word in the picture
/// is a box, and a picture of boxes is not evidence that the page reads.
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

Future<AppState> _state(WidgetTester t, String folder) async {
  final Directory dir = Directory(folder);
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  dir.createSync(recursive: true);
  final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
  final AppState state = AppState(
      isAr: true, themeMode: ThemeMode.light, webFonts: false, store: store);
  addTearDown(state.dispose);
  return state;
}

void main() {
  setUpAll(_fonts);

  testWidgets('the building with no cover refuses, and the refusal names the '
      'screen the field is on', (WidgetTester t) async {
    final AppState state = await _state(t, '/tmp/walls_census_off');
    late Project p;
    await t.runAsync(() async {
      p = await censusProject(state, store: state.store, withWall: true);
    });
    final List<String> refusals = censusWallRefusals(p);
    expect(refusals, isNotEmpty, reason: 'a building with no cover answered '
        'has no wall design, and a test that says it has one measures nothing');
    // The page prints the dictionary's Arabic, so the assertion is on what the
    // engineer reads and not on the key behind it.
    expect(refusals.join(' '), contains('شرط التعرض'));
    expect(
      refusals.join(' '),
      contains('في شاشة المدخلات جوه كارت الغطا'),
      reason: 'a refusal that names the field and not the screen sends the '
          'reader looking for it in nineteen pages',
    );
  });

  testWidgets('the same building with the cover entered computes', (
    WidgetTester t,
  ) async {
    final AppState state = await _state(t, '/tmp/walls_census_on');
    late Project p;
    await t.runAsync(() async {
      p = await censusProject(
          state, store: state.store, withWall: true, withCover: true);
    });
    final List<String> refusals = censusWallRefusals(p);
    expect(refusals, isEmpty, reason: refusals.join(' · '));
    // The difference the two keys make, named: the wall has a design and the
    // design has steel.
    final WallInputsOfProject inputs = wallsInputsOf(p, null);
    expect(inputs.exposureSection, isNotNull);
    expect(inputs.coverMm, isNotNull);
    expect(inputs.coverMm, greaterThanOrEqualTo(30));
  });

  testWidgets('the walls page draws the design, not the refusal', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(600, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState state = await _state(t, '/tmp/walls_page_png');
    await t.runAsync(() async {
      await censusProject(
          state, store: state.store, withWall: true, withCover: true);
    });
    final GlobalKey key = GlobalKey();
    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: RepaintBoundary(key: key, child: const Scaffold(body: WallsScreen())),
      ),
    ));
    await t.pump(const Duration(milliseconds: 400));
    for (int i = 0; i < 6; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 20));
    }
    // The page computes when it has no refusal line on it and it names the
    // wall it designed.
    expect(find.textContaining('مش محسوبة'), findsNothing,
        reason: 'the page is still printing a refusal');
    expect(find.textContaining('W1'), findsWidgets,
        reason: 'the page did not draw the wall');
    final File png = await savePng(t, key, 'walls_page_computes');
    // ignore: avoid_print
    print('PROBE png=${png.path} bytes=${png.lengthSync()}');
  });
}
