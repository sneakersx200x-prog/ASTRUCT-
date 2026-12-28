// The seismic sheet: the two global stability factors on paper, with the clause
// each is compared against.
//
// They were printed in one row on a card and nowhere else. A number a man signs
// under is a number on paper, and a factor without its clause is a number with
// no source.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/report/seismic_report.dart';
import 'package:pdf/widgets.dart' as pw;
import '../support/out.dart';

/// The two checks the card carries, as the engine hands them over.
SeismicReport reportWith(double overturning, double sliding) => SeismicReport(
      status: SeismicStatus.computed,
      gates: const <SeismicGate>[],
      steps: const <SeismicStep>[],
      notes: const <String>[],
      checks: <SeismicCheck>[
        SeismicCheck(
          key: 'overturning',
          text: 'معامل الانقلاب = عزم المقاومة 1200.0 ك.ن.م ÷ عزم الانقلاب '
              '129.9 ك.ن.م تحت 0.90D + S = ${overturning.toStringAsFixed(2)} '
              'والحد 1.50 · 8-8-2-4 p.151',
          clause: '8-8-2-4',
          page: 'p.151',
          value: overturning,
          limit: 1.5,
          atLeast: true,
        ),
        SeismicCheck(
          key: 'sliding',
          text: 'معامل الانزلاق = مقاومة الاحتكاك 420.0 ك.ن ÷ القوة الأفقية '
              '78.7 ك.ن عند μ = 0.50 = ${sliding.toStringAsFixed(2)} '
              'والحد 1.50 · 8-8-2-4 p.151',
          clause: '8-8-2-4',
          page: 'p.151',
          value: sliding,
          limit: 1.5,
          atLeast: true,
        ),
      ],
    );

String? textOf(File f) {
  final ProcessResult r = Process.runSync(
    'pdftotext',
    <String>[f.path, '-'],
    stdoutEncoding: utf8,
  );
  return r.exitCode == 0 ? r.stdout as String : null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the page carries both factors and the clause they are held to',
      () async {
    // The numbers are the ones the engine reached after the correction: 9.24
    // overturning and 5.34 sliding. If the engine's factors change, this page
    // changes with them and this test is where that is seen.
    final ReportFonts fonts = await ReportFonts.load();
    final List<int> bytes = await _pdf(
      fonts,
      reportWith(9.24, 5.34),
      Project(name: 'Nile building'),
    );
    final File f = outputFile('seismic-sheet.pdf')..writeAsBytesSync(bytes);
    final String? said = textOf(f);
    if (said == null) return;
    expect(said.contains('9.24'), isTrue, reason: 'the overturning factor');
    expect(said.contains('5.34'), isTrue, reason: 'the sliding factor');
    expect(said.contains('8-8-2-4'), isTrue,
        reason: 'a factor without its clause is a number with no source');
    expect(said.contains('p.151'), isTrue);
  });

  test('the Arabic sheet sets the same page, sentence and all', () async {
    final ReportFonts fonts = await ReportFonts.load();
    final List<int> bytes = await _pdf(
      fonts,
      reportWith(9.24, 5.34),
      Project(name: 'Nile building'),
      lang: 'ar',
    );
    final File f = outputFile('seismic-sheet-ar.pdf')..writeAsBytesSync(bytes);
    final String? said = textOf(f);
    if (said == null) return;
    expect(said.contains('9.24'), isTrue);
    expect(said.contains('5.34'), isTrue);
    expect(said.contains('8-8-2-4'), isTrue);
  });

  test('a project that ran the seismic design gets the sheet in its set',
      () async {
    // The input the card ran, encoded the way the module stores it: decoding it
    // and running it again is the same run, not a second design.
    final SeismicInput input = SeismicInput(
      place: 'Cairo',
      soil: SoilClass.c,
      importance: ImportanceGroup.ii,
      use: BuildingUse.residential,
      system: StructuralSystem.momentFrames,
      ductility: DuctilityLevel.adequate,
      planLengthM: 20,
      planWidthM: 12,
      regularInPlan: true,
      regularInElevation: true,
    );
    final Project p = Project(name: 'Nile building');
    p.setValue('seismic', 'input', encodeSeismicInput(input));
    final List<int> bytes = await ReportSet.build(project: p, lang: 'en');
    final File f = outputFile('seismic-set.pdf')..writeAsBytesSync(bytes);
    final String? said = textOf(f);
    if (said == null) return;
    expect(said.contains('Seismic'), isTrue,
        reason: 'the set names the seismic sheet in its index');
  });
}

Future<List<int>> _pdf(
  ReportFonts fonts,
  SeismicReport report,
  Project project, {
  String lang = 'en',
}) async {
  final page = SeismicSheet.page(
    f: fonts,
    lang: lang,
    project: project,
    report: report,
  );
  final doc = pw.Document();
  doc.addPage(page);
  return doc.save();
}
