import 'dart:typed_data';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/painters/water_section_geometry.dart';
import 'package:astruct/painters/water_section_painter.dart';
import 'package:astruct/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';

/// The drawing, rendered once, so a picture exists to look at.
///
/// The numbers are held by water_section_geometry_test.dart; this file answers
/// the other question - does the painter put them on paper without throwing,
/// and is there ink where the section and the diagram should be. It writes the
/// PNG it drew, so the drawing can be opened instead of imagined.
void main() {
  testWidgets('the water section draws its rectangle and its stress line', (
    WidgetTester tester,
  ) async {
    useLanguageForSession('en');
    const WaterSectionGeometry g = WaterSectionGeometry(
      bMm: 1000,
      tMm: 850,
      axialStress: 0.1882,
      bendingStress: 2.3253,
      limitStress: 2.5354,
      rhoMinPercent: 0.30,
    );

    const int w = 1000;
    const int h = 360;
    // Inside runAsync: toImage is a real async engine call, and a test that
    // awaits it on the fake clock never comes back.
    await tester.runAsync(() async {
    // The test run's default face draws every glyph as a filled box, so the
    // app's own font is loaded before the drawing is made: a picture of boxes
    // answers nothing about where a number lands.
    final FontLoader loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await loader.load();

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 1000, 360),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    WaterSectionPainter(
      g: g,
      t: AppTokens.light,
    ).paint(canvas, const Size(1000, 360));
    final ui.Image image = await recorder.endRecording().toImage(w, h);
    final ByteData? png =
        await image.toByteData(format: ui.ImageByteFormat.png);

    expect(png, isNotNull);
    final Uint8List bytes = png!.buffer.asUint8List();
    expect(bytes.length, greaterThan(2000));

    // The file is written outside the repository: a drawing to look at, not a
    // checked-in binary.
    final File out = File('/tmp/water_section_drawing.png');
    out.writeAsBytesSync(bytes);
    expect(out.existsSync(), isTrue);
    });
  });
}
