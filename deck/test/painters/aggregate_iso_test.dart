import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/aggregate_iso_geometry.dart';
import 'package:astruct/painters/aggregate_iso_painter.dart';
import 'package:astruct/theme/tokens.dart';

/// The aggregate picture, painted and then looked at as pixels.
///
/// The picture's whole job is a comparison, so the checks are about the
/// comparison: a grain smaller than the reference draws more grains than a
/// bigger one, the picture is not blank, and two sizes do not paint the same
/// picture.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // The app's own faces, registered the way the deck's golden tests register
    // them: the Arabic face against its own name and against the default family
    // too, because a painter's label carries no theme and falls back to the
    // default. A test that draws boxes proves the words came from the dictionary
    // and nothing about the picture the user will look at.
    const faces = {
      'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
      'Roboto': 'assets/fonts/NotoSansArabic-Regular.ttf',
    };
    for (final e in faces.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)
        ..addFont(
          Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())),
        );
      await l.load();
    }
  });


  Future<ui.Image> paint(double sizeMm, {bool angular = true}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    AggregateIsoPainter(
      sizeMm: sizeMm,
      angular: angular,
      t: AppTokens.light,
    ).paint(canvas, const Size(360, 200));
    return recorder.endRecording().toImage(360, 200);
  }

  Future<int> inkPixels(ui.Image image) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    var n = 0;
    for (var i = 3; i < bytes.length; i += 4) {
      if (bytes[i] > 8) n++;
    }
    return n;
  }

  test('the picture is painted, not blank', () async {
    final image = await paint(20);
    expect(await inkPixels(image), greaterThan(500));
  });

  test('a smaller grain means more grains, and the count is the engine\'s', () {
    // The engine's own count, asked for rather than typed: a 10 mm grain puts
    // more grains in the same volume than a 40 mm one.
    expect(grainCountFor(10), greaterThan(grainCountFor(20)));
    expect(grainCountFor(20), greaterThan(grainCountFor(40)));
  });

  test('two sizes do not paint the same picture', () async {
    final small = await paint(10);
    final large = await paint(40);
    final a = (await small.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    final b = (await large.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) diff++;
    }
    expect(diff, greaterThan(1000), reason: 'the size has to show');
  });

  test('the picture is kept for the sweep that looks at it', () async {
    final image = await paint(20);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('/tmp/aggregate-iso.png').writeAsBytesSync(png!.buffer.asUint8List());
    expect(File('/tmp/aggregate-iso.png').lengthSync(), greaterThan(1000));
  });
}
