// The walls page on the phone the user holds: 360 by 780.
//
// Measured on the head before the fix, at 400 wide: "A RenderFlex overflowed by
// 24 pixels on the right", on the row of walls_screen.dart:663 - the load's
// label, its number and its source badge, with nothing that could give. A row
// that runs off the screen takes a field or a number with it, and a number
// nobody can read is not on the page at all.
//
// The picture is written at the same 360, so the image and the assertion are
// the same frame.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/screens/walls/walls_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/theme/tokens.dart';

import 'support/census_project.dart';
import 'support/screen_png.dart';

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

  testWidgets('the walls page fits a 360 phone, with a wall designed on it', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(360, 3000);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final Directory dir = Directory('/tmp/walls_360');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final ProjectStore store = ProjectStore(files: IoProjectFiles(dir));
    final AppState state = AppState(
        isAr: true, themeMode: ThemeMode.light, webFonts: false, store: store);
    addTearDown(state.dispose);
    await t.runAsync(() async {
      await censusProject(
          state, store: store, withWall: true, withCover: true);
    });

    // Every overflow the page prints, collected rather than thrown: the test
    // asserts the list is empty, and names the line when it is not.
    final List<String> overflows = <String>[];
    final void Function(FlutterErrorDetails)? previous = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      final String text = details.exceptionAsString();
      if (text.contains('overflowed')) {
        final String widget = details.context?.toString() ?? '';
        overflows.add('${text.split('\n').first} $widget');
        return;
      }
      previous?.call(details);
    };
    addTearDown(() => FlutterError.onError = previous);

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
    // The page has a wall on it: a picture of a refusal is not a picture of a
    // page that computes.
    expect(find.textContaining('W1'), findsWidgets);
    expect(overflows, isEmpty, reason: overflows.join('\n'));

    final File png = await savePng(t, key, 'walls_page_360');
    // ignore: avoid_print
    print('PROBE png=${png.path} bytes=${png.lengthSync()}');
  });
}
