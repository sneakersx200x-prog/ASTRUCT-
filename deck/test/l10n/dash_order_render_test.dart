@Tags(<String>['diagnostic'])
library;

// Does a Latin-digit reference flip its dash inside an Arabic line?
//
// The results panel was read as printing `8-4` where the code says `4-8`. At
// 6x the line was `(معادلتين ٤-٨ و٤-٩)` - the order was right, and the digits
// were Arabic-Indic. So the question is a picture, not an argument: render the
// same reference three ways, big, in an Arabic paragraph, and look.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFonts() async {
  const Map<String, String> faces = <String, String>{
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Inter': 'assets/fonts/Inter.ttf',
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
  setUpAll(_loadFonts);

  testWidgets('three ways to write one clause', (WidgetTester t) async {
    t.view.physicalSize = const Size(1000, 700);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    const TextStyle style = TextStyle(
      fontFamily: 'IBM Plex Sans Arabic',
      fontSize: 44,
      color: Colors.white,
      height: 1.8,
    );

    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey<String>('shot'),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            color: const Color(0xFF121212),
            padding: const EdgeInsets.all(24),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // 1. Latin digits, bare.
                Text('جدول 4-8 و 4-9', style: style),
                // 2. Latin digits, isolated.
                Text('جدول \u20664-8\u2069 و \u20664-9\u2069', style: style),
                // 3. Arabic-Indic digits - what the panel actually printed.
                Text('جدول ٤-٨ و ٤-٩', style: style),
                // 4. A mixed reference: Latin digits and an Arabic letter.
                Text('بند 4-2-2-4-ب', style: style),
                Text('بند 6-8-3-6-ب', style: style),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));

    final RenderRepaintBoundary boundary =
        t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey<String>('shot')));
    await t.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
      final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/dash-order.png').writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('shot dash-order ${image.width}x${image.height}');
    });
    await t.pumpWidget(const SizedBox.shrink());
  });
}
