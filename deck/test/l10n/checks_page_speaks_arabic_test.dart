// The checks page, on an Arabic phone, read the way the engineer reads it.
//
// The page renders thousands of paragraphs and every one of them is a sentence
// he reads. Eleven of them printed English: the bearing row's method sentence,
// and the footing's shrinkage requirement - one sentence per row, differing
// only by its two numbers, which is one sentence with slots.
//
// The count is of rendered paragraphs with no Arabic letter in them. The guard
// prints the sentences themselves, because a count nobody can see the evidence
// behind is a number to repeat and not a number to trust.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/shell/app_shell.dart';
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

void main() {
  setUpAll(_fonts);

  testWidgets('the checks page prints no English sentence', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    final AppState state = AppState(webFonts: false, isAr: true)..navId = 'checks';
    addTearDown(state.dispose);
    state.openProject(referenceProject(name: 'reference'));

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          // The app wraps every page in this Directionality (lib/app.dart);
          // without it the test draws the Arabic page left to right, which is
          // a page the user never sees.
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const AppShell(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    final RegExp arabic = RegExp('[\u0621-\u064A]');
    // A paragraph of numbers and units is not a sentence: `437.296 mm2/m  /
    // 145.765 mm2/m` has no verb and no words, and it is right as it stands.
    final RegExp words = RegExp('[A-Za-z]{3,}');
    var examined = 0;
    final List<String> latin = <String>[];
    for (final Element e in find.byType(RichText).evaluate()) {
      final String text = (e.widget as RichText).text.toPlainText().trim();
      if (text.isEmpty) continue;
      examined++;
      if (text.length < 30 || arabic.hasMatch(text)) continue;
      if (!words.hasMatch(text)) continue;
      latin.add(text);
    }

    expect(examined, greaterThan(1000),
        reason: 'the guard read $examined paragraphs; a page this size that '
            'rendered nothing proves nothing');
    expect(latin.toSet(), isEmpty,
        reason: '${latin.toSet().length} sentences print English on an Arabic '
            'page: ${latin.toSet().take(3)}');
  });
}
