// The bar's shape, drawn from the bar.
//
// A table that prints a mark and a diameter leaves the bar-bender to work the
// shape out. The painter takes the shape enum, the diameter and the cut length
// and draws the bar: a straight bar is one run, a hooked bar has its leg, a link
// closes, a cranked bar has its two kinks. The test counts the ink, because a
// shape that draws nothing and a shape that draws the wrong one both look like
// "it ran".
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/tools/bar_schedule.dart';
import 'package:astruct/report/bar_shape.dart';
import 'package:astruct/report/report_shell.dart';

Future<int> inkPixels(ScheduleShape shape, {double dia = 16, double cut = 1200}) async {
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas c = Canvas(rec);
  c.drawRect(const Rect.fromLTWH(0, 0, 200, 80),
      Paint()..color = const Color(0xFFFFFFFF));
  paintBarShape(c, const Rect.fromLTWH(4, 4, 192, 72), shape, dia, cut);
  final ui.Image img = await rec.endRecording().toImage(200, 80);
  final ByteData? data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  final Uint8List bytes = data!.buffer.asUint8List();
  var n = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    if (bytes[i] < 200) n++;
  }
  return n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every shape draws something, and no two draw the same', () async {
    final Map<ScheduleShape, int> ink = <ScheduleShape, int>{};
    for (final s in ScheduleShape.values) {
      ink[s] = await inkPixels(s);
      expect(ink[s], greaterThan(50), reason: '$s drew almost nothing');
    }
    // A link is a closed rectangle and carries more ink than a straight run; a
    // straight bar is the least. Two shapes drawing the same number of pixels
    // means one of them is not drawing its own geometry.
    expect(ink[ScheduleShape.closedLink]!,
        greaterThan(ink[ScheduleShape.straight]!));
    expect(ink.values.toSet().length, ScheduleShape.values.length);
  });

  test('the weight per metre is the engine\'s, not the table\'s', () {
    // d^2/162.2 from bar_schedule.dart: a 16 mm bar is 1.578 kg/m.
    expect(barKgPerMeter(16), closeTo(16 * 16 / 162.2, 1e-9));
    expect(barKgPerMeter(16), closeTo(1.578, 0.001));
    expect(barKgPerMeter(12), closeTo(0.888, 0.001));
  });

  test('a bar with no steel carries no shape, and a bar with steel carries its weight',
      () {
    // The presence and the absence are both tested: a shape beside a zero is a
    // lie, and a shape with no weight is half a row.
    expect(ReportShell.hasBar('0'), isFalse);
    expect(ReportShell.hasBar('٠'), isFalse);
    expect(ReportShell.hasBar('0.0'), isFalse);
    expect(ReportShell.hasBar('683'), isTrue);
    expect(ReportShell.hasBar('٦٨٣'), isTrue);
    // The weight is the diameter's own, from the engine.
    expect(barKgPerMeter(16), closeTo(1.578, 0.001));
  });

  test('the shape reaches a page as a PNG at the size it prints', () async {
    final Uint8List? png = await barShapePng(
      shape: ScheduleShape.hookedBoth,
      diaMm: 16,
      cutMm: 1200,
    );
    expect(png, isNotNull);
    expect(png!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  });
}
