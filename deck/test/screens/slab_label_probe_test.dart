// What the slab page actually prints for the dead part of the load. Written to
// settle a reading of a 10 px label in a screenshot: the dictionary says
// "الجزء الميت من الحمل", the picture was read as "العزوم الميتة من الحمل", and
// only the widget's own string can say which one is on the glass.
//
//   flutter test test/screens/slab_label_probe_test.dart
@Tags(<String>['probe'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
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
  name: 'probe',
  modules: <String, Map<String, dynamic>>{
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
    'slab': <String, dynamic>{
      'fcu': 30,
      'fy': 420,
      'cover': 25,
      'barDia': 12,
      'thickness': 140,
      'wu': 13,
      'wLive': 2,
    },
  },
);

void main() {
  setUpAll(_fonts);

  testWidgets('every label on the slab page that mentions the load',
      (WidgetTester t) async {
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
        home: const Scaffold(body: SlabScreen()),
      ),
    ));
    await t.pumpAndSettle();

    for (final Element e in find.byType(Text).evaluate()) {
      final String s = (e.widget as Text).data ?? '';
      if (s.contains('الحمل') || s.contains('ميت')) {
        print('LABEL: $s');
      }
    }
  });
}
