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
import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/painters/beam_section_geometry.dart';
import 'package:astruct/painters/beam_section_painter.dart';
import 'package:astruct/painters/column_section_geometry.dart';
import 'package:astruct/painters/footing_plan_geometry.dart';
import 'package:astruct/painters/column_section_painter.dart';
import 'package:astruct/painters/slab_section_geometry.dart';
import 'package:astruct/report/report_build.dart';
import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/report/sheet_drawing_page.dart';
import '../support/out.dart';
import '../fixtures/cover_fixture.dart';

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
    const double paperW = 212;
    const double paperH = 41;
    final SlabSectionGeometry g = SlabSectionGeometry.build(
      paperW: paperW,
      paperH: paperH,
      thicknessMm: 180,
      coverMm: testCoverMm,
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
    // Inside the paper is not enough: a word on the edge reads as a cut word,
    // and the reader sees the page, not the coordinates. A drawing keeps a
    // margin, and the margin is part of the drawing.
    const double marginPt = 3 * ptPerMm;
    for (final (String text, double x0, double y0, double x1, double y1) in w) {
      expect(x0, greaterThanOrEqualTo(marginPt),
          reason: '"$text" is inside the paper but on its edge');
      expect(x1, lessThanOrEqualTo(wPt - marginPt),
          reason: '"$text" is inside the paper but on its edge');
      expect(y0, greaterThanOrEqualTo(marginPt),
          reason: '"$text" is inside the paper but on its edge');
      expect(y1, lessThanOrEqualTo(hPt - marginPt),
          reason: '"$text" is inside the paper but on its edge');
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
    liveKnm2: 2.0,
    waiverRow: DeflectionTableRow.solid,
    teeFactor: 1.0,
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
    // The sheet's own margin, not just the paper: a word on the edge reads as
    // a cut word however exact its coordinates are.
    const double marginPt = 3 * ptPerMm;
    for (final (String text, double x0, double y0, double x1, double y1) in w) {
      expect(x0, greaterThanOrEqualTo(marginPt),
          reason: '"$text" is inside the sheet but on its edge');
      expect(x1, lessThanOrEqualTo(pageW - marginPt),
          reason: '"$text" is inside the sheet but on its edge');
      expect(y0, greaterThanOrEqualTo(marginPt),
          reason: '"$text" is inside the sheet but on its edge');
      expect(y1, lessThanOrEqualTo(pageH - marginPt),
          reason: '"$text" is inside the sheet but on its edge');
    }
  });

  test('the column section keeps a margin and does not overprint itself',
      () async {
    // The same check on another drawing: the rule is the drawing's, not the
    // slab's. A section whose dimension sits on the paper's edge is a section
    // whose number is half printed.
    final ReportFonts f = await ReportFonts.load();
    const double paperH = 150;
    final double paperW = ColumnSectionGeometry.widthMmFor(
      paperH: paperH,
      bMm: 800,
      hMm: 800,
      shape: ColumnShape.rectangular,
    );
    final ColumnSectionGeometry g = ColumnSectionGeometry.build(
      paperW: paperW,
      paperH: paperH,
      bMm: 800,
      hMm: 800,
      barCount: 34,
      coverMm: testCoverMm,
      barDiaMm: 16,
      tieDiaMm: 8,
    );
    final pw.Document doc = pw.Document();
    doc.addPage(pw.Page(
      pageFormat:
          PdfPageFormat(paperW * ptPerMm, paperH * ptPerMm, marginAll: 0),
      build: (pw.Context ctx) => sheetDrawing(
        marks: g.marks,
        labels: g.labels,
        fonts: f,
        widthMm: paperW,
        heightMm: paperH,
      ),
    ));
    final List<(String, double, double, double, double)>? w =
        words(await doc.save());
    if (w == null) {
      markTestSkipped('pdftotext is not installed');
      return;
    }
    expect(w, isNotEmpty);
    const double marginPt = 3 * ptPerMm;
    for (final (String text, double x0, double y0, double x1, double y1) in w) {
      expect(x0, greaterThanOrEqualTo(marginPt), reason: '"$text" on the edge');
      expect(x1, lessThanOrEqualTo(paperW * ptPerMm - marginPt),
          reason: '"$text" on the edge');
      expect(y0, greaterThanOrEqualTo(marginPt), reason: '"$text" on the edge');
      expect(y1, lessThanOrEqualTo(paperH * ptPerMm - marginPt),
          reason: '"$text" on the edge');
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

  test('the beam section and the footing plan keep the same margin', () async {
    // Every drawing on the deck, not the two that were handy: the guard is a
    // property of a drawing, and a property tested on two of four is a
    // property nobody can rely on.
    final ReportFonts f = await ReportFonts.load();
    final BeamDesignInputs inputs = BeamDesignInputs(coverMm: testCoverMm, fcu: 30, fy: 400);
    final ContinuousBeamResult result =
        ContinuousBeam(<BeamSpan>[const BeamSpan(lengthM: 6, wKnm: 25)])
            .solve();
    final BeamDesign design = designBeamLine(result, inputs);
    const double beamH = 150;
    final double beamW = (beamH - 18) * inputs.widthMm / design.depthMm + 18;
    final BeamSectionGeometry beam = BeamSectionGeometry.build(
      paperW: beamW,
      paperH: beamH,
      design: design,
      inputs: inputs,
      barCall: BeamSectionPainter.barCallFor(design, inputs),
      withBarCall: false,
    );
    final FootingPlanGeometry plan = FootingPlanGeometry.build(
      paperW: 120,
      paperH: 150,
      sizeBM: 2650,
      sizeLM: 2700,
      columnBMm: 400,
      columnHMm: 400,
      barsB: 16,
      barsL: 16,
      coverMm: 60,
      barDiaMm: 16,
      bandWidthMm: 800,
      labelB: '2650',
      labelL: '2700',
      labelColumn: '400 × 400',
      meshB: const <(double, double, double, double)>[
        (-3000, 600, 3000, 600),
        (-3000, -600, 3000, -600),
      ],
      meshL: const <(double, double, double, double)>[
        (600, -3000, 600, 3000),
        (-600, -3000, -600, 3000),
      ],
    );
    final double columnW = ColumnSectionGeometry.widthMmFor(
      paperH: 150,
      bMm: 800,
      hMm: 800,
      shape: ColumnShape.rectangular,
    );
    final ColumnSectionGeometry column = ColumnSectionGeometry.build(
      paperW: columnW,
      paperH: 150,
      bMm: 800,
      hMm: 800,
      barCount: 34,
      coverMm: testCoverMm,
      barDiaMm: 16,
      tieDiaMm: 8,
    );
    final (double, double, List<SheetMark>, List<SheetLabel>) columnHere =
        (columnW, 150, column.marks, column.labels);
    final SlabSectionGeometry slab = SlabSectionGeometry.build(
      paperW: 212,
      paperH: 41,
      thicknessMm: 180,
      coverMm: testCoverMm,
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
    final (double, double, List<SheetMark>, List<SheetLabel>) slabHere =
        (212, 41, slab.marks, slab.labels);
    // The list of drawings is collected from the code, not written here: every
    // `*_geometry.dart` under lib/painters is a drawing, and a drawing the
    // guard does not know about fails the test instead of passing unexamined.
    // A file that is named `_geometry.dart` but draws no sheet: the tank's
    // stress diagram is a figure on a screen, it has no marks and no labels,
    // and there is nothing here to put on a page. The list is written down so
    // the rule stays "every sheet drawing is checked" instead of "every file
    // with this suffix is a drawing" - and a name here that no longer exists
    // fails, so the exemption cannot outlive its reason.
    const Map<String, String> notOnASheet = <String, String>{
      'water_section_geometry.dart':
          'the tank stress diagram: a screen figure with no marks or labels',
    };
    final List<String> geometryFiles = Directory('lib/painters')
        .listSync()
        .whereType<File>()
        .map((File f) => f.uri.pathSegments.last)
        .where((String n) => n.endsWith('_geometry.dart'))
        .where((String n) => !notOnASheet.containsKey(n))
        .toList()
      ..sort();
    for (final String exempt in notOnASheet.keys) {
      expect(File('lib/painters/$exempt').existsSync(), isTrue,
          reason: '$exempt is exempted and does not exist any more');
      final String source = File('lib/painters/$exempt').readAsStringSync();
      expect(source.contains('List<SheetMark>') || source.contains('SheetLabel'),
          isFalse,
          reason: '$exempt draws on a sheet after all, so it is not exempt');
    }
    final Map<String, (double, double, List<SheetMark>, List<SheetLabel>)>
        drawn = <String, (double, double, List<SheetMark>, List<SheetLabel>)>{
      'beam_section_geometry.dart': (beamW, beamH, beam.marks, beam.labels),
      'footing_plan_geometry.dart': (120, 150, plan.marks, plan.labels),
      'column_section_geometry.dart': columnHere,
      'slab_section_geometry.dart': slabHere,
    };
    for (final String file in geometryFiles) {
      expect(drawn.containsKey(file), isTrue,
          reason: '$file draws on the sheet and this guard does not check it');
    }
    // ignore: avoid_print
    print('drawings checked: ${drawn.length} of ${geometryFiles.length} '
        'geometry files');
    expect(drawn.length, geometryFiles.length,
        reason: 'every geometry file is checked');
    for (final (String name, double wMm, double hMm, List<SheetMark> marks,
            List<SheetLabel> labels)
        in <(String, double, double, List<SheetMark>, List<SheetLabel>)>[
      for (final MapEntry<String, (double, double, List<SheetMark>, List<SheetLabel>)> e
          in drawn.entries)
        (e.key, e.value.$1, e.value.$2, e.value.$3, e.value.$4),
    ]) {
      final pw.Document doc = pw.Document();
      doc.addPage(pw.Page(
        pageFormat:
            PdfPageFormat(wMm * ptPerMm, hMm * ptPerMm, marginAll: 0),
        build: (pw.Context ctx) => sheetDrawing(
          marks: marks,
          labels: labels,
          fonts: f,
          widthMm: wMm,
          heightMm: hMm,
        ),
      ));
      final List<(String, double, double, double, double)>? found =
          words(await doc.save());
      if (found == null) {
        markTestSkipped('pdftotext is not installed');
        return;
      }
      expect(found, isNotEmpty, reason: 'the $name carries numbers');
      const double marginPt = 3 * ptPerMm;
      for (final (String text, double x0, double y0, double x1, double y1)
          in found) {
        expect(x0, greaterThanOrEqualTo(marginPt),
            reason: '$name: "$text" on the edge');
        expect(x1, lessThanOrEqualTo(wMm * ptPerMm - marginPt),
            reason: '$name: "$text" on the edge');
        expect(y0, greaterThanOrEqualTo(marginPt),
            reason: '$name: "$text" on the edge');
        expect(y1, lessThanOrEqualTo(hMm * ptPerMm - marginPt),
            reason: '$name: "$text" on the edge');
      }
      for (var i = 0; i < found.length; i++) {
        for (var j = i + 1; j < found.length; j++) {
          final (String ta, double ax0, double ay0, double ax1, double ay1) =
              found[i];
          final (String tb, double bx0, double by0, double bx1, double by1) =
              found[j];
          final double overlapX =
              (ax1 < bx1 ? ax1 : bx1) - (ax0 > bx0 ? ax0 : bx0);
          final double overlapY =
              (ay1 < by1 ? ay1 : by1) - (ay0 > by0 ? ay0 : by0);
          expect(overlapX > 0.4 && overlapY > 0.4, isFalse,
              reason: '$name: "$ta" and "$tb" are printed over each other');
        }
      }
    }
  });
}
