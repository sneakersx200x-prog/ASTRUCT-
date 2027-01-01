// The loads page with the clause on it: the chain, then every equation of
// 3-2-1-1 with this project answer beside it.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/loads/loads_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _loadFonts() async {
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
      name: 'عمارة سكنية',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5],
          'ySpans': <double>[6, 6],
          'floors': 2,
          'storeyHeights': <double>[3.0, 3.0],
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
          'roofFinishes': 1.2,
          'live': 3.0,
          'roofLive': 1.5,
        },
      },
    );

void main() {
  setUpAll(_loadFonts);
  setUp(() => useLanguageForSession('ar'));
  tearDown(clearLanguageOverride);

  testWidgets('the combinations card, with the chain above it',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    s.openProject(_project());
    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        // The app wraps every page in this Directionality (lib/app.dart);
        // without it the host draws the Arabic page left to right and the
        // golden is a picture of a page the user never sees.
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        home: const Scaffold(body: LoadsScreen()),
      ),
    ));
    await tester.pump();
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/shots/loads_combinations_ar.png'));
  });
}
