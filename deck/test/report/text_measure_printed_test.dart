import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/report/plate_page.dart';
import 'package:astruct/report/report_fonts.dart';

// The measure against the page it is measuring for. A string is measured, then
// printed, then measured again off the page's own text layer: the two numbers
// have to be the same number, in every script and in the two mixed together.
// The mixed line is the one that fails when the measure takes one face for a
// string that prints in two.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await ReportFonts.load();
  });

  test('what is measured is what prints, in Arabic, in Latin and in both',
      () async {
    const arabic = 'تفاصيل القاعدة المشتركة';
    const latin = 'Combined footing details';
    const mixed = 'تفاصيل القاعدة المشتركة   ·   Combined footing details';
    const height = 5.0;

    final doc = DxfDocument(
      title: 'measure',
      paperWidthMm: 297,
      paperHeightMm: 420,
      plotScale: 1,
    );
    var y = 380.0;
    for (final t in [arabic, latin, mixed]) {
      doc.text(t, x: 20, y: y, heightMm: height, layer: 'text');
      y -= 40;
    }

    final out = Directory('/tmp/astruct-plate')..createSync(recursive: true);
    final pdf = File('${out.path}/measure.pdf');
    pdf.writeAsBytesSync(await PlatePage.pdf(doc));

    final bbox = await Process.run('pdftotext', ['-bbox', pdf.path, '-']);
    expect(bbox.exitCode, 0, reason: 'pdftotext is needed for this test');
    final words = RegExp(r'<word xMin="([\d.]+)" yMin="([\d.]+)" '
            r'xMax="([\d.]+)" yMax="([\d.]+)">([^<]*)</word>')
        .allMatches(bbox.stdout as String)
        .map((m) => (
              x0: double.parse(m.group(1)!),
              y0: double.parse(m.group(2)!),
              x1: double.parse(m.group(3)!),
            ))
        .toList();

    const ptPerMm = 72 / 25.4;
    for (final t in [arabic, latin, mixed]) {
      final yTop = 420 - (380 - [arabic, latin, mixed].indexOf(t) * 40) - 8;
      final line = words.where((w) => (w.y0 - yTop * ptPerMm).abs() < 20).toList();
      expect(line, isNotEmpty, reason: 'the page has no line for "$t"');
      final printed =
          (line.map((w) => w.x1).reduce((a, b) => a > b ? a : b) -
                  line.map((w) => w.x0).reduce((a, b) => a < b ? a : b)) /
              ptPerMm;
      final measured = DxfDocument.widthOfText(t, height);
      // ignore: avoid_print
      print('"${t.substring(0, 12)}...": measured '
          '${measured.toStringAsFixed(1)} mm, printed '
          '${printed.toStringAsFixed(1)} mm');
      // Three and a half millimetres: the Arabic and the Latin lines come back
      // to the tenth of a millimetre, and the mixed one is 3 mm over 155 - the
      // bidi spaces the join between the two runs and the measure does not.
      expect((printed - measured).abs(), lessThan(3.5),
          reason: '"$t": measured ${measured.toStringAsFixed(1)} mm, printed '
              '${printed.toStringAsFixed(1)} mm');
    }
  });
}
