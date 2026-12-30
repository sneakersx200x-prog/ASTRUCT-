// The columns page and the board, counted: how many columns the page prints
// and how many rows the board says pass. A number, not an opinion.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

Project _project() => Project(
  name: 'b501q',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[4, 4, 4],
      'floors': 5.0,
      'storeyHeights': <double>[3.5, 3, 3, 3, 3],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    },
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
    'column': <String, dynamic>{'ke': 1.0},
  },
);

void main() {
  setUpAll(_fonts);

  testWidgets('the columns page, counted', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    useLanguageForSession('ar');
    final AppState s = AppState(webFonts: false)..isAr = true;
    addTearDown(s.dispose);
    s.openProject(_project());
    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Scaffold(body: ColumnsScreen()),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 600));

    final List<String> printed = <String>[
      for (final Text t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null) t.data!,
    ];
    final Set<String> codes = <String>{
      for (final String l in printed)
        for (final RegExpMatch m in RegExp(r'\bC\d+-G\d+\b').allMatches(l)) m.group(0)!,
    };
    final String header = printed.firstWhere(
        (String l) => l.contains('أدوار') || l.contains('دور'),
        orElse: () => '(no header line)');
    // ignore: avoid_print
    print('COLUMNS page: codes=${codes.length} ${codes.take(30).toList()}');
    // ignore: avoid_print
    print('COLUMNS header: $header');
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/probe_columns_page.png'));
  });
}
