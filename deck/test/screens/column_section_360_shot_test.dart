// The column's section on a 360-wide phone, on its own: the whole drawing in
// one picture, so a section that runs off its card is seen here and not on his
// phone.
//
//   flutter test test/screens/column_section_360_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/painters/column_section_painter.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/theme/tokens.dart';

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

final GlobalKey shot = GlobalKey();

void main() {
  setUpAll(_fonts);

  // Two sections: the one his grid designed, and a deep one, so the drawing is
  // seen to fit its box and not only its own aspect ratio.
  for (final (String name, double b, double h, int bars) in <
      (String, double, double, int)>[
    ('section_360_450x450', 450, 450, 8),
    ('section_360_300x900', 300, 900, 10),
  ]) {
    testWidgets('$name at 360 wide', (WidgetTester t) async {
      t.view.physicalSize = const Size(720, 720);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.reset);

      final AppState state = AppState(isAr: true, webFonts: false);
      addTearDown(state.dispose);

      await t.pumpWidget(AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: Builder(
            builder: (BuildContext context) => Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 360,
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: RepaintBoundary(
                        key: shot,
                        child: CustomPaint(
                        painter: ColumnSectionPainter(
                          bMm: b,
                          hMm: h,
                          barCount: bars,
                          coverMm: 25,
                          barDiaMm: 16,
                          tieDiaMm: 8,
                          // The ties the design carries, and where the two
                          // numbers a reader cannot check came from: the card
                          // passes both, and the picture has to show them.
                          tieEndMm: 100,
                          tieMidMm: 200,
                          confineLengthMm: 600,
                          sourceNote: 'the section chosen by the engine · '
                              'the cover from the project, table 4-13',
                          t: context.tokens,
                        ),
                      ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      await t.pump();

      // Nothing may be painted outside the box it was given: a section that
      // overflows its card is the defect this picture exists to catch.
      expect(t.takeException(), isNull);
      // The drawing's own box: a section that runs past its card is a section
      // clipped on his phone, and this is where that is seen.
      final Size drawn = t.getSize(find.byType(CustomPaint).last);
      expect(drawn.width, 360);
      expect(drawn.height, 360);
      final File png = await savePng(t, shot, name);
      expect(png.existsSync(), isTrue);
    });
  }
}
