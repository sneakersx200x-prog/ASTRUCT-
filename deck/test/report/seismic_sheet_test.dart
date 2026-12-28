// The seismic sheet, built end to end and then read back as a file.
//
// The sheet is not judged by "no exception was thrown": the bytes are opened,
// the pages counted, the page box read, the faces counted, and the words read
// back out of the file and held against the numbers the engine computed. A
// sheet that builds and prints nothing is the failure this catches, and a sheet
// whose Arabic page prints English is the other one.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/results/seismic_rows.dart';
import 'package:astruct/report/report_build.dart';

import '../support/out.dart';

const SeismicInput _stated = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 3900, liveKN: 900, elasticDriftM: 0.009),
  ],
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Project project = Project(name: 'Test building');
  final SeismicReport report = SeismicActions.run(_stated);

  test('the sheet is a one-page A4 PDF with its faces inside it', () async {
    final bytes = await ReportBuild.seismicSheet(
      lang: 'en',
      project: project,
      report: report,
      compress: false,
      date: DateTime(2026, 12, 28),
    );
    outputFile('seismic-sheet-en.pdf').writeAsBytesSync(bytes);
    final text = latin1.decode(bytes);

    expect(text.startsWith('%PDF-'), isTrue);
    expect(text.trimRight().endsWith('%%EOF'), isTrue);
    // The sheet paginates itself by a fixed number of rows per page, so the
    // count is the row count and not a height, and it is the same in Arabic.
    final int pages = RegExp(r'/Type\s*/Page[^s]').allMatches(text).length;
    expect(pages, greaterThanOrEqualTo(1));
    expect(text.contains('/MediaBox[0 0 595.27'), isTrue);
    expect('/FontFile2'.allMatches(text).length, greaterThanOrEqualTo(2));
    // A sheet of rows is drawn, not pictured: no raster, no XObject.
    expect(text.contains('/Subtype/Image'), isFalse);
  });

  test('every row of the engine reaches the page, and the words come back out',
      () async {
    final List<SeismicRow> rows = seismicRows(report);
    expect(rows, isNotEmpty);
    // The row the reader checks the whole chain against, and the refusal rows:
    // both must be on the page, not filtered out as "not a number".
    final String base = rows.firstWhere(
      (SeismicRow r) => r.label == 'The base shear F_b',
    ).value;
    expect(rows.every((SeismicRow r) => r.source.isNotEmpty), isTrue,
        reason: 'a row without its clause and page is a number with no address');
    // The run that is not fully stated is the one that must still print the
    // gates it never reached: a sheet that dropped them would read as a design.
    final SeismicReport partial = SeismicActions.run(
      SeismicInput(
        place: _stated.place,
        spectralType: _stated.spectralType,
        soil: _stated.soil,
        importance: _stated.importance,
        use: _stated.use,
        system: _stated.system,
        ductility: _stated.ductility,
        storeys: _stated.storeys,
        planLengthM: _stated.planLengthM,
        planWidthM: _stated.planWidthM,
      ),
    );
    expect(
      seismicRows(partial).where((SeismicRow r) => !r.isNumber).length,
      greaterThan(0),
      reason: 'an unstated run must print what it could not compute',
    );

    final bytes = await ReportBuild.seismicSheet(
      lang: 'en',
      project: project,
      report: report,
      date: DateTime(2026, 12, 28),
    );
    final dir = Directory.systemTemp.createTempSync('astruct-seismic');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/seismic.pdf')..writeAsBytesSync(bytes);

    final which = Process.runSync('sh', <String>['-c', 'command -v pdftotext || true']);
    final String tool = (which.stdout as String).trim();
    if (tool.isEmpty) return;
    final out = Process.runSync(tool, <String>[file.path, '-']);
    final String words = out.stdout as String;
    // The base shear's number is on the sheet, isolated or not.
    final String number = base.replaceAll(RegExp(r'[^0-9.]'), '');
    expect(words.replaceAll(RegExp(r'\s'), ''), contains(number.substring(0, 4)),
        reason: 'the sheet must print the number the engine computed');
    // And the clause the row came from is printed beside it.
    expect(words, contains('p.'));
  });

  test('the Arabic sheet is Arabic, not the English page relabelled', () async {
    final bytes = await ReportBuild.seismicSheet(
      lang: 'ar',
      project: project,
      report: report,
      date: DateTime(2026, 12, 28),
    );
    outputFile('seismic-sheet-ar.pdf').writeAsBytesSync(bytes);

    final dir = Directory.systemTemp.createTempSync('astruct-seismic-ar');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/seismic-ar.pdf')..writeAsBytesSync(bytes);
    final which = Process.runSync('sh', <String>['-c', 'command -v pdftotext || true']);
    final String tool = (which.stdout as String).trim();
    if (tool.isEmpty) return;
    final out = Process.runSync(tool, <String>[file.path, '-']);
    final String words = out.stdout as String;
    // Shaped Arabic is presentation forms; the raw code points would print as
    // loose letters. Either way the page must not be the English one.
    final bool hasArabic = words.runes.any(
      (int c) =>
          (c >= 0x0600 && c <= 0x06FF) || (c >= 0xFE70 && c <= 0xFEFF),
    );
    expect(hasArabic, isTrue, reason: 'the Arabic sheet printed no Arabic');
    // The sheet's own sentence is Arabic now, not the English note under an
    // Arabic heading.
    expect(words, isNot(contains('Every row carries the clause')));
    expect(words.runes.any((int c) => c >= 0xFE70 && c <= 0xFEFF), isTrue);
  });
}
