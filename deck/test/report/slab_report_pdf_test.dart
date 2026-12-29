import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/arabic_shape.dart';
import 'package:astruct/report/report_build.dart';
import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/report/slab_report.dart';

/// The slab sheet, built end to end and then read back as a file.
///
/// The test does not settle for "no exception was thrown": it opens the bytes,
/// counts the pages, reads the page box, counts the embedded faces, and then -
/// when poppler is on the machine - reads the words back out of the file and
/// holds them against the numbers the engine computed. A sheet that builds and
/// prints nothing is exactly the failure this catches.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const inputs = SlabInputs(
    fcu: 30,
    fy: 400,
    cover: 25,
    barDiameter: 12,
    thickness: 180,
  );

  final panel = designOneWayPanel(
    spanM: 4.0,
    otherSpanM: 8.0,
    wu: 12.5,
    fcu: inputs.fcu,
    fy: inputs.fy,
    thickness: inputs.thickness,
    cover: inputs.cover,
    barDiameter: inputs.barDiameter,
    continuity: 1,
  liveKnm2: 2.0,
  waiverRow: DeflectionTableRow.solid,
  teeFactor: 1.0,
  );

  final project = Project(name: 'Test building');

  test('the fonts the writer asks for are in the bundle', () async {
    // A PDF that cannot load its face throws before it draws anything, and on
    // his phone that was the button that failed five times. This holds the
    // three assets the writer names.
    final f = await ReportFonts.load();
    expect(f.latin, isNotNull);
    expect(f.bold, isNotNull);
    expect(f.arabic, isNotNull);
    expect(f.latinBytes.lengthInBytes, greaterThan(10000));
  });

  test('the Arabic shaper joins letters and reverses the line', () {
    final shaped = shapeArabic('البلاطة');
    // Not the stored code points: the writer would print them isolated and in
    // the wrong order.
    expect(shaped, isNot('البلاطة'));
    // Presentation forms only: 0xFE70-0xFEFF.
    expect(
      shaped.runes.every((c) => c >= 0xFE70 && c <= 0xFEFF),
      isTrue,
      reason: 'every letter must be a contextual form, got '
          '${shaped.runes.map((c) => c.toRadixString(16)).join(" ")}',
    );
    // The credit line the footer prints goes through the same path.
    final credit = shapeArabic('جميع الحقوق محفوظة');
    expect(credit.runes.any((c) => c >= 0xFE70 && c <= 0xFEFF), isTrue);
  });

  test('the slab sheet is a real one-page PDF at the size its kind takes',
      () async {
    final bytes = await ReportBuild.slabSheet(
      lang: 'en',
      project: project,
      inputs: inputs,
      panel: panel,
      compress: false,
      date: DateTime(2026, 12, 27),
    );
    // Kept for the sweep that renders the page and looks at it; a test that
    // only asserts numbers leaves the page unlooked at.
    File('/tmp/astruct-slab-en.pdf').writeAsBytesSync(bytes);
    final text = latin1.decode(bytes);

    expect(text.startsWith('%PDF-'), isTrue);
    expect(text.trimRight().endsWith('%%EOF'), isTrue);
    // One page, and it is A3 in points: a sheet that carries a drawing is A3
    // whatever its table happened to need.
    // One page. The writer names the object without a space, so the check
    // reads the bytes rather than a pretty printer's version of them.
    expect(RegExp(r'/Type\s*/Page[^s]').allMatches(text).length, 1);
    expect(text.contains('/MediaBox[0 0 841.88'), isTrue);
    // The two faces travel inside the file, so it prints on a machine that has
    // neither Manrope nor Noto.
    expect('/FontFile2'.allMatches(text).length, greaterThanOrEqualTo(2));

    // The drawing is vector, not a picture: the section, the bars, the
    // dimension lines and the leaders are path operators in the content
    // stream. A page with no drawing has almost none.
    final strokes =
        RegExp(r'(?<![A-Za-z])l(?![A-Za-z])').allMatches(text).length;
    expect(strokes, greaterThan(40),
        reason: 'the drawing must be drawn, not described');
    // The drawing is still the page's own lines: a printer can set it at any
    // size and nothing on it is a screenshot of the app. The only rasters
    // allowed are the bar glyphs beside the steel rows - one per row that is a
    // bar - drawn at the size they print (300 dpi at 34 x 12 pt), not a picture
    // of a table.
    final images = RegExp('/Subtype\s*/Image').allMatches(text).length;

    // The numbers on the sheet are the engine's, not a mock: the thickness the
    // inputs asked for and the minimum the engine computed.
    final doc = SlabReport(
      lang: 'en',
      project: project,
      inputs: inputs,
      panel: panel,
      date: DateTime(2026, 12, 27),
    );
    // One glyph per steel row, and nothing else: the bar is written as an
    // image and its alpha mask, so the count is two objects per row.
    final barRows = [
      for (final s in doc.sections)
        for (final r in s.rows)
          if (r.shape != null && r.shapeBarCount > 0) r,
    ];
    expect(barRows, hasLength(2), reason: 'As+ and As- are the two bars');
    expect(images, 0,
        reason: 'the bar is drawn as page elements, and the drawing already was');
    // The minimum is a floor, not a bar: no shape. And the two that draw carry
    // the entered diameter, not a diameter typed into the sheet.
    final asMin = doc.sections
        .expand((s) => s.rows)
        .firstWhere((r) => r.label.toLowerCase().contains('min'));
    expect(asMin.shape, isNull);
    for (final r in barRows) {
      expect(r.shapeDiaMm, inputs.barDiameter);
    }
    final values = [
      for (final s in doc.sections)
        for (final r in s.rows) r.value,
    ];
    expect(values, contains(inputs.thickness.toStringAsFixed(0)));
    expect(values, contains(panel.minThickness.requiredMm.toStringAsFixed(0)));
    expect(values, contains(panel.asPos.toStringAsFixed(0)));
    expect(doc.verdictWord, isNot('REVIEW'));
  });

  test('the words come back out of the file', () async {
    final bytes = await ReportBuild.slabSheet(
      lang: 'en',
      project: project,
      inputs: inputs,
      panel: panel,
      date: DateTime(2026, 12, 27),
    );
    final dir = Directory.systemTemp.createTempSync('astruct-report');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/slab.pdf')..writeAsBytesSync(bytes);

    final which = Process.runSync('sh', ['-c', 'command -v pdftotext || true']);
    final tool = (which.stdout as String).trim();
    if (tool.isEmpty) {
      // poppler is not on every machine that runs this suite; the structural
      // assertions above still hold there.
      return;
    }
    final out = Process.runSync(tool, [file.path, '-']);
    final words = out.stdout as String;
    // The sheet names itself: the member in the title block and the basis
    // under it.
    expect(words, contains('Solid slab panel'));
    expect(words, contains('ECP 203-2025'));
    expect(words, contains('${inputs.thickness.toStringAsFixed(0)} mm'));
    expect(words, contains('Minimum thickness'));
    expect(words, contains('As+ required'));
    // His own credit line is on the sheet, in Arabic.
    expect(words.contains('52022085'), isTrue);
  });
}
