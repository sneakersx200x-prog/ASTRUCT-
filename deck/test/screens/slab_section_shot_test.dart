// The solid slab's section on its own, at the card's own width: the picture
// main asks for, with the engine's numbers on it.
//
//   flutter test test/screens/slab_section_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/slab_section_painter.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/screen_png.dart';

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

/// His panel: 5.00 by 6.00 m, 140 mm thick, 25 mm cover, 12 mm bar, 13 kN/m2.
Project _project() => Project(
  name: 'بلاطة ٥×٦',
  modules: <String, Map<String, dynamic>>{
    // The spans and the load are the building's on this page: the panel's
    // fields read the model when a project is open, so a project without one
    // has no panel to design.
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 5,
      'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.5,
      'plaster': 0.5,
      'partitions': 1.0,
      'extra': 0.5,
      'roofFinishes': 1.5,
      'live': 2.0,
      'roofLive': 1.5,
    },
    // The cover is the cover module's, keyed by member: the page reads it from
    // `cover/slab`, and a `slab.cover` is a key nothing reads.
    'cover': <String, dynamic>{'slab': 25},
    'slab': <String, dynamic>{
      'fcu': 30,
      'fy': 420,
      // The continuous edges are an input the page refuses without: an empty
      // field read as zero designs a continuous panel as simply supported.
      'shortContinuity': 0,
      'longContinuity': 0,
      'barDia': 12,
      'thickness': 140,
      'spanM': 5,
      'otherSpanM': 6,
      'wu': 13,
      'wLive': 2,
    },
  },
);

final GlobalKey shot = GlobalKey();

void main() {
  setUpAll(_fonts);

  testWidgets('the solid panel section, 360 wide', (WidgetTester t) async {
    t.view.physicalSize = const Size(720, 8000);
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
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: RepaintBoundary(
            key: shot, child: const Scaffold(body: SlabScreen())),
      ),
    ));
    await t.pumpAndSettle();

    final Finder section = find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is SlabSectionPainter,
    );
    expect(section, findsOneWidget,
        reason: 'the solid panel must draw its section');
    expect(t.takeException(), isNull);

    final File png = await savePng(t, shot, 'slab_section_360');
    expect(png.existsSync(), isTrue);
  });
}
