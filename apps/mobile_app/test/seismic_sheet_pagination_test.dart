// A page whose content grows until it drops its last row was already one row
// from dropping it. On 26 December two extra assumptions pushed the vertical
// spectrum's row off the seismic sheet, and nothing said so.
//
// This is the guard: add rows to the assumptions and assert that every one of
// them is on the paper, that the page count grows, and that nothing leaves the
// page box.

import 'dart:io';

import 'package:astruct/report/seismic_pdf.dart';
import 'package:astruct/report/report_shell.dart';
import 'package:astruct/report/report_fonts.dart';
import 'report_position.dart';
import 'package:astruct/seismic_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

SeismicInput _input() => SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.iii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: [
    for (var k = 0; k < 6; k++)
      const SeismicStorey(
        heightM: 3,
        deadKN: 1000,
        liveKN: 0,
        elasticDriftM: 0.0018,
      ),
  ],
  planLengthM: 20,
  planWidthM: 20,
  driftElements: DriftElementKind.ductile,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.5,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('assumptions paginate, and every one of them is on the paper', () async {
    final base = SeismicActions.run(_input());
    // Fifteen assumptions: two and a half pages at six a page.
    final many = [
      ...base.notes,
      for (var k = 0; k < 15; k++) 'ASSUM-${(k + 1).toString().padLeft(2, '0')}',
    ];
    final report = SeismicReport(
      status: base.status,
      gates: base.gates,
      steps: base.steps,
      notes: many,
      checks: base.checks,
      values: base.values,
    );

    final fonts = await ReportFonts.load();
    final doc = pw.Document();

    // The count the footer prints and the pages it prints on are one number,
    // and it is counted with the sheet's own faces: a count that is not
    // measured is the estimate that dropped a row in the first place.
    final expected =
        2 + SeismicPdfReport.noteChunksOf(many, fonts: fonts, doc: doc).length + 1;
    expect(
      SeismicPdfReport.sheetCountFor(report, fonts: fonts, doc: doc),
      expected,
    );
    expect(expected, greaterThan(3), reason: 'this test is about growing');

    final pdf = SeismicPdfReport(
      lang: 'en',
      projectName: 'p',
      revision: 'A',
      date: DateTime(2026, 12, 26),
      isDemo: false,
      report: report,
    );
    final pages = pdf.pages(fonts, doc, firstSheet: 1, sheetCount: expected);
    expect(pages, hasLength(expected));
    for (final p in pages) {
      doc.addPage(p);
    }
    final bytes = await doc.save();
    final file = File('/tmp/seismic-pagination.pdf')..writeAsBytesSync(bytes);
    expect(bytes.length, greaterThan(2000));

    // Nothing leaves the page box, on any of the pages.
    expectWordsInsideThePage(bytes, what: 'the paginated seismic sheet');

    final text = Process.runSync('pdftotext', ['-layout', file.path, '-'])
        .stdout
        .toString();
    // Every assumption is on the paper: none was dropped by a page that ran out.
    for (var k = 1; k <= 15; k++) {
      expect(
        text,
        contains('ASSUM-${k.toString().padLeft(2, '0')}'),
        reason: 'assumption $k was dropped from the sheet',
      );
    }
    // And the limits section still lands, on the last page.
    expect(text, contains('WHAT THIS SHEET DOES NOT DO'));
  });

  test('a note longer than a page is split, not dropped', () async {
    final base = SeismicActions.run(_input());
    // 700 characters: one assumption, taller than the room a page has for rows.
    final long = 'LONG-NOTE ' + ('the base shear is carried on six frames ' * 20);
    final notes = [...base.notes, long];
    final report = SeismicReport(
      status: base.status,
      gates: base.gates,
      steps: base.steps,
      notes: notes,
      checks: base.checks,
      values: base.values,
    );

    final fonts = await ReportFonts.load();
    final doc = pw.Document();
    final chunks = SeismicPdfReport.noteChunksOf(notes, fonts: fonts, doc: doc);
    // The long note is not one row: it was split on its own words.
    expect(
      chunks.expand((c) => c).where((n) => n.contains('(1/')).length,
      greaterThanOrEqualTo(1),
      reason: 'the long note was split and marked',
    );

    final pdf = SeismicPdfReport(
      lang: 'en',
      projectName: 'p',
      revision: 'A',
      date: DateTime(2026, 12, 27),
      isDemo: false,
      report: report,
    );
    final total = SeismicPdfReport.sheetCountFor(report, fonts: fonts, doc: doc);
    final pages = pdf.pages(fonts, doc, firstSheet: 1, sheetCount: total);
    for (final p in pages) {
      doc.addPage(p);
    }
    final bytes = await doc.save();
    final file = File('/tmp/seismic-long-note.pdf')
      ..writeAsBytesSync(bytes);
    expectWordsInsideThePage(bytes, what: 'a sheet with a 700-character note');
    final text = Process.runSync('pdftotext', ['-layout', file.path, '-'])
        .stdout
        .toString();
    expect(text, contains('LONG-NOTE'));
    // The end of the note is on the paper, not past the bottom of a page.
    expect(text, contains('six frames'));
  });
}
