import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import 'app_frame.dart';

/// Three ways to keep a number in place inside an Arabic line, drawn at 4x so
/// the pixels answer: an isolate (U+2066 ... U+2069), a left-to-right mark
/// (U+200E), and nothing at all.
const String _sentence = 'الغطاء من جدول 4-13 لكل قسم من 1 لـ4 غطاءين 20/20 · 20/25';

String _isolated() {
  final out = StringBuffer();
  var i = 0;
  final run = RegExp(r'[A-Za-z0-9][A-Za-z0-9.,:/·×%+\-]*');
  while (i < _sentence.length) {
    final m = run.matchAsPrefix(_sentence, i);
    if (m == null) {
      out.write(_sentence[i]);
      i++;
      continue;
    }
    out.write('\u2066${m.group(0)}\u2069');
    i = m.end;
  }
  return out.toString();
}

String _lrm() {
  final out = StringBuffer();
  var i = 0;
  final run = RegExp(r'[A-Za-z0-9][A-Za-z0-9.,:/·×%+\-]*');
  while (i < _sentence.length) {
    final m = run.matchAsPrefix(_sentence, i);
    if (m == null) {
      out.write(_sentence[i]);
      i++;
      continue;
    }
    out.write('\u200e${m.group(0)}');
    i = m.end;
  }
  return out.toString();
}

Future<void> _shot(WidgetTester tester, String text, String name) async {
  tester.view.physicalSize = const Size(1400, 230);
  tester.view.devicePixelRatio = 4;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme(Brightness.dark),
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: RepaintBoundary(
          child: Container(
            color: const Color(0xFF101014),
            padding: const EdgeInsets.all(10),
            alignment: Alignment.centerRight,
            child: Text(
              text,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontFamily: 'NotoSansArabic',
                fontFamilyFallback: ['Manrope'],
                fontSize: 15,
                height: 1.6,
                color: Color(0xFFEDEDF2),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  testWidgets('isolate', (tester) async {
    await loadAppFonts();
    await _shot(tester, _isolated(), 'bidi_isolate');
  });

  testWidgets('lrm', (tester) async {
    await loadAppFonts();
    await _shot(tester, _lrm(), 'bidi_lrm');
  });

  testWidgets('plain', (tester) async {
    await loadAppFonts();
    await _shot(tester, _sentence, 'bidi_plain');
  });
}
