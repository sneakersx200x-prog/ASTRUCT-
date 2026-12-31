// Does the bidi isolation pass put squares on an English screen?
//
// 277 values in the dictionary wrap a number or a word in U+2066..U+2069 so an
// Arabic line keeps its order. The question the merge asked is whether those
// two characters, which are invisible formatting characters with no glyph,
// draw a missing-glyph box when the line is English. Two pictures answer it:
// the same five lines with and without the isolates, in English, at 360.
@Tags(<String>['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';

Future<void> _load(String family, String path) async {
  final File f = File(path);
  if (!f.existsSync()) return;
  final FontLoader l = FontLoader(family);
  l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

const List<String> _plain = <String>[
  'plain: the cover is 30 mm.',
  'plain: cl 4-3-1-2 applies.',
  'plain: the commit is saved.',
  'plain: L/480 and L/240.',
];

const List<String> _isolated = <String>[
  'isolated: the cover is \u206630\u2069 mm.',
  'isolated: cl \u20664-3-1-2\u2069 applies.',
  'isolated: the \u2066commit\u2069 is saved.',
  'isolated: \u2066L/480\u2069 and \u2066L/240\u2069.',
];

Widget _page(bool arabic) {
  final TextStyle style = TextStyle(
    fontFamily: arabic ? 'IBM Plex Sans Arabic' : 'Inter',
    fontSize: 18,
    height: 1.6,
    color: const Color(0xFFFFFFFF),
  );
  return Directionality(
    textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
    child: RepaintBoundary(
      key: const ValueKey<String>('shot'),
      child: ColoredBox(
        color: const Color(0xFF101418),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < _plain.length; i++) ...<Widget>[
                Text(_plain[i], style: style),
                Text(_isolated[i], style: style),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _load('Inter', 'assets/fonts/Inter.ttf');
    await _load('IBM Plex Sans Arabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
  });

  Future<void> shoot(WidgetTester tester, String name, bool arabic) async {
    useLanguageForSession(arabic ? 'ar' : 'en');
    addTearDown(clearLanguageOverride);
    await tester.binding.setSurfaceSize(const Size(360, 420));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: _page(arabic)),
    ));
    await tester.pumpAndSettle();
    final RenderRepaintBoundary boundary = tester
        .renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey<String>('shot')));
    final Uint8List? bytes = await tester.runAsync<Uint8List?>(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    });
    expect(bytes, isNotNull, reason: 'no pixels for $name');
    Directory('/downloads').createSync(recursive: true);
    File('/downloads/isolate-$name.png').writeAsBytesSync(bytes!);
    // ignore: avoid_print
    print('SHOT /downloads/isolate-$name.png');
  }

  testWidgets('isolates in English', (WidgetTester tester) async {
    await shoot(tester, 'en', false);
  });

  testWidgets('isolates in Arabic', (WidgetTester tester) async {
    await shoot(tester, 'ar', true);
  });
}
