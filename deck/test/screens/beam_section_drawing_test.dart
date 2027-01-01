@Tags(<String>['golden'])
library;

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

  testWidgets('a 250x600 section with 5 D16 prints its own numbers and scale', (WidgetTester t) async {
    t.view.physicalSize = const Size(360, 340);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    const drawing = BeamSectionDrawing(
      widthMm: 250,
      depthMm: 600,
      coverMm: 25,
      barDiaMm: 16,
      barCount: 5,
      stirrupSpacingMm: 150,
    );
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
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                drawing,
                const SizedBox(height: 8),
                SizedBox(
                  width: 340,
                  child: Text(
                    textAlign: TextAlign.center,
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
                    scaleDenominator: drawing.scaleDenominator,
                  ),
                  style: const TextStyle(fontSize: 10, color: Color(0xFF8A8F98)),
                ),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 200));
    // Every symbol in an output has to arrive: the caption is a mixed
    // Arabic/Latin string and the bar symbol is the first thing that goes
    // missing when a string is reordered or a font falls back.
    final String caption = beamSectionCaption(
      widthMm: 250,
      depthMm: 600,
      coverMm: 25,
      barDiaMm: 16,
      barCount: 5,
      topBarCount: 2,
      stirrupDiaMm: 8,
      stirrupLegs: 2,
      scaleDenominator: 5,
    );
    expect(caption.contains('·'), isFalse, reason: 'one property per line, no separator: $caption');
    expect(caption.contains('Ø'), isTrue, reason: caption);
    expect(caption.contains('Ø8'), isTrue, reason: caption);
    expect(caption.contains('08'), isFalse, reason: caption);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/beam_section.png'));
  });
}
