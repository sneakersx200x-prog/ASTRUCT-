@Tags(<String>['golden'])
library;

// The section at the size it is printed, not at thumbnail size.
//
// A drawing that reads on a 360 dp screen can print as a faint smudge: the
// screen scales it down and the eye fills in what the paper will not. So this
// renders at A4 (210 x 297 mm) at 150 dpi, which is 1240 x 1754 px, and the
// drawing is placed at the size the report gives it.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/beam_section_drawing.dart';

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

void main() {
  setUpAll(() async {
    await _fonts();
    useLanguageForSession('ar');
  });

  testWidgets('the beam section at A4 150dpi', (WidgetTester t) async {
    // A4 at 150 dpi.
    t.view.physicalSize = const Size(1240, 1754);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState s = AppState(webFonts: false, isAr: true);
    addTearDown(s.dispose);
    await t.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        // The app lays every page out in the language's direction
        // (lib/app.dart); a host that does not is not the page the user sees.
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFF0E0F12),
          body: Padding(
            padding: const EdgeInsets.all(60),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Drawn at 1.5x the on-screen size: a report prints the section
                // larger than a phone shows it.
                Transform.scale(
                  scale: 1.5,
                  alignment: Alignment.topLeft,
                  child: const BeamSectionDrawing(
                    widthMm: 250,
                    depthMm: 600,
                    coverMm: 25,
                    barDiaMm: 16,
                    barCount: 5,
                    stirrupSpacingMm: 150,
                  ),
                ),
                const SizedBox(height: 200),
                SizedBox(
                  width: 600,
                  child: Text(
                    beamSectionCaption(
                      widthMm: 250,
                      depthMm: 600,
                      coverMm: 25,
                      barDiaMm: 16,
                      barCount: 5,
                      topBarCount: 2,
                      stirrupDiaMm: 8,
                      stirrupLegs: 2,
                      stirrupSpacingMm: 150,
                      scaleDenominator: 5,
                    ),
                    style: const TextStyle(fontSize: 14, color: Color(0xFFB9BFC9), height: 1.6),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/beam_section_print.png'));
  });
}
