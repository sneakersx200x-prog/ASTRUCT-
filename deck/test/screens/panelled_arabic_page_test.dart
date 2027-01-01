// The crossed-beams page, in Arabic, read the way the engineer reads it.
//
// The basis sentences - where the numbers come from, printed under them - were
// built in the engine and printed as they stood, so an Arabic page carried a
// paragraph of English in the middle of it. No guard saw them: a sentence built
// in a builder is neither a `tr()` literal (key_guard looks at those) nor a
// `noteAr` field (note_keys_translated looks at those), so it fell between the
// two guards and reached the page.
//
// This reads the painted text, not the widget's source: a paragraph with no
// Arabic letter in it on an Arabic page is the defect, wherever the sentence
// was built.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/panelled/panelled_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/arabic_page_guard.dart';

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

/// The panel the screen is read on: the five numbers the page asks for, the
/// build-up it averages, and a beam.
Project _panel() => Project(
  name: 'panel',
  modules: <String, Map<String, dynamic>>{
    'panelled': <String, dynamic>{
      'aggregate': 20,
      'shortSpan': 5,
      'longSpan': 6,
      'thickness': 140,
      'covering': 1.5,
      'live': 2.0,
      'width': 250,
      'depth': 600,
      'beamLength': 45,
      'cover': 25,
      'bar': 16,
      'fcu': 30,
      'fy': 420,
      'w': 0,
      'stirrup': 8,
    },
  },
);

void main() {
  setUpAll(_fonts);

  testWidgets('an Arabic page prints no English sentence, and clips no '
      'paragraph', (WidgetTester tester) async {
    // The height is the page's whole length, so every card is built and the
    // scan sees the last one: a lazy list would hide exactly the card the
    // engineer complained about.
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    final AppState state = AppState(webFonts: false, isAr: true);
    state.openProject(_panel());
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          // The app wraps every page in this Directionality (lib/app.dart).
          // Without it the page is drawn left to right in Arabic: a page the
          // user never sees, and a picture of a defect that is not there.
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const Scaffold(body: PanelledScreen()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expectArabicPage(tester);
  });
}
