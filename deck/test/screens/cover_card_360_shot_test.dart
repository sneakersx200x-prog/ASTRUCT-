// The cover card on a 360-wide phone, in Arabic, on a project with no exposure
// section: the picture a person reads to see where the dash, the sentence and
// the button land in RTL.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/inputs_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/screen_png.dart';
import '../support/out.dart';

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

final GlobalKey shot = GlobalKey();

Project _project() => Project(
  name: 'مبنى النيل',
  modules: <String, Map<String, dynamic>>{
    'cover': <String, dynamic>{
      'slab': 25.0,
      'beam': 25.0,
      'column': 25.0,
      'footing': 75.0,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0, 'barDia': 12.0},
  },
);

void main() {
  setUpAll(_fonts);

  testWidgets('cover card, 360 wide, Arabic, no section', (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 2400);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: shot,
            child: const Scaffold(body: InputsScreen()),
          ),
        ),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));

    // The card is below the fold: bring it into the frame before the picture.
    final Finder message = find.textContaining('مفيش فئة تعرض');
    await t.scrollUntilVisible(message, 300, scrollable: find.byType(Scrollable).first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    // Back off a little: scrollUntilVisible puts the sentence on the top edge,
    // and the rows above it - the dashes the card prints - are what the picture
    // is for. A frame that starts mid-sentence shows the fix and hides the
    // thing it fixed.
    await t.drag(find.byType(Scrollable).first, const Offset(0, 320));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));

    expect(t.takeException(), isNull);
    expect(message, findsWidgets);
    expect(find.byType(TextButton), findsWidgets);

    final File out = await savePng(t, shot, 'cover-card-ar-360-no-section');
    // The picture is for the eye; copy it where a person can open it.
    out.copySync('${outputDir().path}/cover-card-ar-360-no-section.png');
    // ignore: avoid_print
    print('SHOT ${out.path} -> ${outputDir().path}/cover-card-ar-360-no-section.png');
  });
}
