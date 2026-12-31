// The picture of the uplift row on the page it was written for.
//
// The row is a sentence under every pad, and a sentence is only proved by
// looking at it: the source of the string can be right while the page prints it
// in English inside an Arabic row, or clips it, or never reaches the row.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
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

Project _project() {
  final Project p = Project(name: 'uplift');
  p.setValue('model', 'xSpans', <double>[5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 2);
  p.setValue('model', 'storeyHeights', <double>[3.0, 3.0]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.setValue('model', 'columnEndCase', 1);
  p.setValue('model', 'columnBraceX', 1);
  p.setValue('model', 'columnBraceY', 1);
  p.setValue('model', 'braceConditions', true);
  p.setValue('loads', 'gConc', 25.0);
  p.setValue('loads', 'finishes', 1.995);
  p.setValue('loads', 'plaster', 0.4);
  p.setValue('loads', 'partitions', 1.0);
  p.setValue('loads', 'extra', 0.0);
  p.setValue('loads', 'roofFinishes', 2.0);
  p.setValue('loads', 'live', 2.0);
  p.setValue('loads', 'roofLive', 2.0);
  p.setValue('soil', 'bearing', 250);
  p.setValue('soil', 'foundingDepth', 1.5);
  p.setValue('soil', 'unitWeight', 18.0);
  p.setValue('footings', 'cover', 50);
  p.setValue('footings', 'fcu', 30);
  p.setValue('footings', 'fy', 400);
  p.setValue('footings', 'serviceRatio', 1.44496908375492);
  p.setValue('footings', 'concreteDensity', 25.0);
  // The exposure section of table 4-11: the cover, and the column design that
  // reads it, refuse without it on this head.
  // The covers the column design reads: entered, not inferred.
  p.setValue('cover', 'column', 40);
  p.setValue('cover', 'beam', 40);
  p.setValue('cover', 'crackSection', 'third');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  return p;
}

void main() {
  setUpAll(_fonts);

  testWidgets('the footings page prints the uplift state under every pad',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const Scaffold(body: FootingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(FootingsScreen),
      matchesGoldenFile('goldens/uplift_row_ar.png'),
    );
    clearLanguageOverride();
  });
}
