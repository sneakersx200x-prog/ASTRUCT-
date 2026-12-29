// The columns page on a 360-wide phone, in both languages, with the picture
// written for a person to read.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/shell/app_shell.dart';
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

Project _project() => Project(
  name: 'مبنى سكني نموذجي',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 5,
      'storeyHeights': <double>[3.1, 3.1, 3.1, 3.1, 3.1],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
      'stairI': 1,
      'stairJ': 0,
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
    'slab': <String, dynamic>{
      'fcu': 30,
      'fy': 420,
      'cover': 25,
      'barDia': 12,
      'thickness': 140,
      'spanM': 5,
      'otherSpanM': 6,
      'wu': 12.5,
    },
    'soil': <String, dynamic>{
      'bearing': 250,
    },
    // The footings page reads its own module, not the soil card's: the founding
    // depth, the cover it is designed with and the two densities are its
    // numbers, and without them the page refuses before it draws.
    'footings': <String, dynamic>{
      'foundingDepth': 1.5,
      'cover': 75,
      'fcu': 30,
      'fy': 400,
      'serviceRatio': 1.4,
      'soilDensity': 18,
      'concreteDensity': 25,
    },
    'cover': <String, dynamic>{'crackSection': 'second'},
    'stair': <String, dynamic>{'landingSupport': 'beam'},
  },
);

final GlobalKey shot = GlobalKey();


void main() {
  setUpAll(_fonts);
  for (final bool isAr in <bool>[true, false]) {
    testWidgets('columns, 360 wide, ${isAr ? 'Arabic' : 'English'}',
        (WidgetTester t) async {
      t.view.physicalSize = const Size(720, 5200);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.reset);

      final AppState state = AppState(isAr: isAr, webFonts: false);
      addTearDown(state.dispose);
      state.openProject(_project());
      state.navId = 'columns';

      final GlobalKey shot = GlobalKey();
      await t.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: isAr, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) => Directionality(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            child: w!,
          ),
          home: RepaintBoundary(key: shot, child: const AppShell()),
        ),
      ));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(t.takeException(), isNull);
      final List<String> texts = find
          .descendant(of: find.byType(AppShell), matching: find.byType(Text))
          .evaluate()
          .map((Element e) => (e.widget as Text).data ?? '')
          .where((String s) => s.trim().isNotEmpty)
          .toList();
      for (final String s in texts) {
        print('T ${isAr ? "AR" : "EN"} | $s');
      }
      await savePng(t, shot, 'columns_${isAr ? "ar" : "en"}');
    });
  }
}
