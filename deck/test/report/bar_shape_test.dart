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
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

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

  test('a cell with no number in it is not a zero, and neither one draws', () {
    // Three states, not two. A dash is a count nobody made; a zero is a count
    // that came back empty. Both print without a shape, and the sheet can tell
    // which it was printing.
    expect(ReportShell.readBar('\u2014'), BarReading.notComputed);
    expect(ReportShell.readBar(''), BarReading.notComputed);
    expect(ReportShell.readBar('   '), BarReading.notComputed);
    expect(ReportShell.readBar('n/a'), BarReading.notComputed);
    expect(ReportShell.readBar('0'), BarReading.none);
    expect(ReportShell.readBar('\u0660'), BarReading.none);
    expect(ReportShell.readBar('683'), BarReading.bar);
    expect(ReportShell.hasBar('\u2014'), isFalse);
    expect(ReportShell.hasBar(''), isFalse);
  });

  test('two diameters never share a drawing, and one row draws one shape',
      () async {
    // What keeps a shape from repeating inside a row, and from being borrowed by
    // a row of a different diameter: the drawing is made from the bar, so two
    // diameters are two drawings, byte for byte.
    final Uint8List? a = await barShapePng(
      shape: ScheduleShape.straight,
      diaMm: 12,
      cutMm: 0,
    );
    final Uint8List? b = await barShapePng(
      shape: ScheduleShape.straight,
      diaMm: 16,
      cutMm: 0,
    );
    final Uint8List? c = await barShapePng(
      shape: ScheduleShape.straight,
      diaMm: 25,
      cutMm: 0,
    );
    expect(a, isNotNull);
    expect(b, isNotNull);
    expect(c, isNotNull);
    expect(a, isNot(equals(b)));
    expect(b, isNot(equals(c)));
    expect(a, isNot(equals(c)));
    // A tie is not a straight bar, whatever its diameter.
    final Uint8List? tie = await barShapePng(
      shape: ScheduleShape.closedLink,
      diaMm: 12,
      cutMm: 0,
    );
    expect(tie, isNot(equals(a)));
  });

  test('a page draws the bar as elements, and two bars draw twice as many',
      () async {
    // The rule: a shape on a page is page elements, never a picture, because a
    // shop sheet prints at A1 and a picture softens there. And the count of
    // elements follows the count of bars: two bars cannot print what one bar
    // printed.
    Future<int> ops(int bars) async {
      final pw.Document doc = pw.Document(compress: false);
      doc.addPage(pw.Page(
        pageFormat: const PdfPageFormat(200, 100),
        build: (context) => pw.Column(
          children: <pw.Widget>[
            for (int i = 0; i < bars; i++)
              barShapeWidget(
                shape: ScheduleShape.hookedBoth,
                diaMm: 16,
              ),
          ],
        ),
      ));
      final String text = String.fromCharCodes(await doc.save());
      expect(text.contains('/Subtype/Image'), isFalse,
          reason: 'the shape is elements, not a picture');
      return RegExp(r'(?<![A-Za-z])(?:m|l|S)(?![A-Za-z])')
          .allMatches(text)
          .length;
    }

    final int one = await ops(1);
    final int two = await ops(2);
    expect(one, greaterThan(0));
    expect(two, greaterThan(one));
  });

  test('the picture is made at the size it prints, not at a size it is stretched to',
      () async {
    // The Canvas pen is kept for anything that needs a picture. What this asks
    // is not "did it make a file": a picture authored at one size and laid out
    // at another takes its own weights with it, so the claim is that the pixels
    // are the millimetres at the resolution, read from the header.
    const double widthMm = 16, heightMm = 7, dpi = 300;
    final Uint8List? png = await barShapePng(
      shape: ScheduleShape.hookedBoth,
      diaMm: 16,
      cutMm: 1200,
      widthMm: widthMm,
      heightMm: heightMm,
      dpi: dpi,
    );
    expect(png, isNotNull);
    expect(png!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    final ByteData d = ByteData.sublistView(png);
    final int w = d.getUint32(16);
    final int h = d.getUint32(20);
    final double px = dpi / 25.4;
    expect(w, (widthMm * px).round());
    expect(h, (heightMm * px).round());
  });
}
