// What a drawing puts on the paper, read back out of the file.
//
// A drawing's labels are placed in paper millimetres, and two things go wrong
// silently: a label past the edge prints as a cut word, and two labels on the
// same line print over each other. Neither is visible in the model and both
// are visible to the reader, so the check is on the finished page: every word
// inside the paper, and no two words sharing a box.
//
// The read needs `pdftotext` (poppler). Where it is not installed the test
// skips rather than fails: a missing tool is not a wrong sheet.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/slab_section_geometry.dart';
import 'package:astruct/report/report_build.dart';
import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/report/sheet_drawing_page.dart';
import '../support/out.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Every word of the page, with the box it occupies, in points from the top
  /// left of the paper.
  List<(String, double, double, double, double)>? words(Uint8List pdf) {
    final File tmp =
        File('${Directory.systemTemp.path}/drawing-layer.pdf')
          ..writeAsBytesSync(pdf);
    final ProcessResult r =
        Process.runSync('pdftotext', <String>['-bbox', tmp.path, '-']);
    if (r.exitCode != 0) return null;
    final RegExp word = RegExp(
      r'<word xMin="([\d.]+)" yMin="([\d.]+)" xMax="([\d.]+)" yMax="([\d.]+)">([^<]*)</word>',
    );
    return <(String, double, double, double, double)>[
      for (final RegExpMatch m in word.allMatches(r.stdout as String))
        (
          m.group(5)!,
          double.parse(m.group(1)!),
          double.parse(m.group(2)!),
          double.parse(m.group(3)!),
          double.parse(m.group(4)!),
        ),
    ];
  }

  test('every word is inside the paper, and no two share a box', () async {
    final ReportFonts f = await ReportFonts.load();
    const double paperW = 208;
    const double paperH = 41;
    final SlabSectionGeometry g = SlabSectionGeometry.build(
      paperW: paperW,
      paperH: paperH,
      thicknessMm: 180,
      coverMm: 25,
      barDiaMm: 12,
      spacingPosMm: 280,
      spacingNegMm: 280,
      hasTopSteel: true,
      shownMm: 1500,
      scaleDenominator: 10,
      barCallBottom: 'Ø12 @ 280 c/c',
      barCallTop: 'Ø12 @ 280 c/c',
      barFaceBottom: 'سفلي',
      barFaceTop: 'علوي',
    );
    final pw.Document doc = pw.Document();
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat(paperW * ptPerMm, paperH * ptPerMm,
          marginAll: 0),
      build: (pw.Context ctx) => sheetDrawing(
        marks: g.marks,
        labels: g.labels,
        fonts: f,
        widthMm: paperW,
        heightMm: paperH,
      ),
    ));
    final Uint8List bytes = await doc.save();
    outputFile('sheet-drawing-page.pdf').writeAsBytesSync(bytes);
    final List<(String, double, double, double, double)>? w = words(bytes);
    if (w == null) {
      markTestSkipped('pdftotext is not installed');
      return;
    }
    expect(w, isNotEmpty);
    final double wPt = paperW * ptPerMm;
    final double hPt = paperH * ptPerMm;
    for (final (String text, double x0, double y0, double x1, double y1) in w) {
      expect(x0, greaterThanOrEqualTo(-0.5),
          reason: '"$text" starts off the left edge of the paper');
      expect(x1, lessThanOrEqualTo(wPt + 0.5),
          reason: '"$text" runs off the right edge of the paper');
      expect(y0, greaterThanOrEqualTo(-0.5),
          reason: '"$text" starts above the top edge of the paper');
      expect(y1, lessThanOrEqualTo(hPt + 0.5),
          reason: '"$text" runs off the bottom edge of the paper');
    }
    for (var i = 0; i < w.length; i++) {
      for (var j = i + 1; j < w.length; j++) {
        final (String ta, double ax0, double ay0, double ax1, double ay1) = w[i];
        final (String tb, double bx0, double by0, double bx1, double by1) = w[j];
        final double overlapX =
            (ax1 < bx1 ? ax1 : bx1) - (ax0 > bx0 ? ax0 : bx0);
        final double overlapY =
            (ay1 < by1 ? ay1 : by1) - (ay0 > by0 ? ay0 : by0);
        expect(overlapX > 0.4 && overlapY > 0.4, isFalse,
            reason: '"$ta" and "$tb" are printed over each other');
      }
    }
  });

  test('every word of the slab sheet is inside the page, by its full box',
      () async {
    // The drawing's own labels are checked above. This is the sheet: the
    // captions under the drawing are page text, and a line that starts on the
    // paper's edge reads as a cut word even when its centre is inside.
    const SlabInputs inputs = SlabInputs(
      fcu: 30,
      fy: 400,
      cover: 25,
      barDiameter: 12,
      thickness: 180,
    );
    final PanelResult panel = designOneWayPanel(
      spanM: 4.0,
      otherSpanM: 8.0,
      wu: 12.5,
      fcu: inputs.fcu,
      fy: inputs.fy,
      thickness: inputs.thickness,
      cover: inputs.cover,
      barDiameter: inputs.barDiameter,
      continuity: 1,
    );
    final Uint8List bytes = await ReportBuild.slabSheet(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      inputs: inputs,
      panel: panel,
      date: DateTime(2026, 12, 27),
    );
    final List<(String, double, double, double, double)>? w = words(bytes);
    if (w == null) {
      markTestSkipped('pdftotext is not installed');
      return;
    }
    expect(w, isNotEmpty);
    // A3, from the sheet's own kind.
    const double pageW = 841.89;
    const double pageH = 1190.55;
    for (final (String text, double x0, double y0, double x1, double y1) in w) {
      expect(x0, greaterThanOrEqualTo(0),
          reason: '"$text" starts off the left edge of the sheet');
      expect(x1, lessThanOrEqualTo(pageW),
          reason: '"$text" runs off the right edge of the sheet');
      expect(y0, greaterThanOrEqualTo(0),
          reason: '"$text" starts above the top edge of the sheet');
      expect(y1, lessThanOrEqualTo(pageH),
          reason: '"$text" runs off the bottom edge of the sheet');
    }
  });
}
