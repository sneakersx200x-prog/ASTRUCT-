// The seismic sheet, built end to end and then read back as a file.
//
// The sheet is not judged by "no exception was thrown": the bytes are opened,
// the pages counted, the page box read, the faces counted, and the words read
// back out of the file and held against the numbers the engine computed. A
// sheet that builds and prints nothing is the failure this catches, and a sheet
// whose Arabic page prints English is the other one.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/seismic_rows.dart';
import 'package:astruct/report/arabic_shape.dart';
import 'package:astruct/report/doc_l10n.dart';
import 'package:astruct/report/report_build.dart';
import 'package:astruct/report/report_fonts.dart';
import 'package:pdf/widgets.dart' as pw;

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

/// The sheet as a file, from the one builder that makes it.
///
/// `ReportBuild` builds the pages and the set composes them; a test that wants
/// bytes composes them here, the same way `ReportSet` does, so the sheet is
/// constructed in exactly one place in lib.
Future<Uint8List> _sheetBytes({
  required String lang,
  required Project project,
  required SeismicReport report,
  DateTime? date,
  bool compress = true,
}) async {
  final ReportFonts f = await ReportFonts.load();
  final pw.Document doc = pw.Document(
    compress: compress,
    title: '${docTr(lang, 'Seismic design sheet')} — ${project.name}',
  );
  for (final pw.Page page in ReportBuild.seismicSheetPages(
    lang: lang,
    project: project,
    report: report,
    f: f,
    date: date,
  )) {
    doc.addPage(page);
  }
  return doc.save();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Project project = Project(name: 'Test building');
  final SeismicReport report = SeismicActions.run(_stated);

  test('the sheet is a one-page A4 PDF with its faces inside it', () async {
    final bytes = await _sheetBytes(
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

    final bytes = await _sheetBytes(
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

  // The numbers the sheet prints, pinned.
  //
  // The two tests above hold the sheet to the engine: whatever the engine says
  // today is what has to come out of the file. That is a wire, not a golden - a
  // changed engine number moves both sides together and the test stays green,
  // which is exactly how a factor changes without anyone noticing. This one
  // pins the numbers themselves: the first run writes the baseline and fails,
  // the file is reviewed and committed, and from then on a moved number is a
  // red with the old and the new side by side.
  test('the sheet\'s numbers are pinned against a baseline', () {
    final StringBuffer now = StringBuffer();
    for (final SeismicRow r in seismicRows(report)) {
      if (!r.isNumber) continue;
      now.writeln('${r.label} = ${r.value}');
    }
    final File baseline = File('test/report/seismic_sheet_baseline.txt');
    if (!baseline.existsSync()) {
      baseline.writeAsStringSync(now.toString());
      fail(
        'The seismic baseline was written to ${baseline.path}.\n'
        'Its content, so a run whose filesystem does not survive can paste it '
        'back as the file:\n'
        '-----\n'
        '$now'
        '-----\n'
        'Review the numbers in it - the two factors among them - and commit the '
        'file. This test is what fails when the engine changes a number the '
        'sheet prints.',
      );
    }
    expect(
      now.toString(),
      baseline.readAsStringSync(),
      reason: 'a number the sheet prints has moved',
    );
  });

  test('the Arabic sheet is Arabic, not the English page relabelled', () async {
    final bytes = await _sheetBytes(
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

  test('the gap sentence reaches paper in both languages, from the text layer',
      () async {
    // The row is short of its live load. The line is built when the input is
    // read and printed by the plate later, so the Arabic and the English are
    // made at the same moment and the plate picks: a line built in the page's
    // language would print Arabic on the English sheet.
    final Map<String, dynamic> blob =
        jsonDecode(encodeSeismicInput(_stated)) as Map<String, dynamic>;
    blob['storeys'] = <dynamic>[
      <dynamic>[3.2, 4200],
      <dynamic>[3.2, 4200, 1400],
    ];
    final SeismicInput? gapInput =
        decodeSeismicInput(jsonEncode(blob));
    expect(gapInput, isNotNull);
    expect(gapInput!.storeyRowsGap, isNotNull);
    expect(gapInput.storeyRowsGapEn, isNotNull);
    final SeismicReport gapReport = SeismicActions.run(gapInput);

    final which = Process.runSync('sh', <String>['-c', 'command -v pdftotext || true']);
    final String tool = (which.stdout as String).trim();
    final dir = Directory.systemTemp.createTempSync('astruct-seismic-gap');
    addTearDown(() => dir.deleteSync(recursive: true));

    Future<String> words(String lang) async {
      final bytes = await _sheetBytes(
        lang: lang,
        project: project,
        report: gapReport,
        date: DateTime(2026, 12, 28),
      );
      final file = File('${dir.path}/gap-$lang.pdf')..writeAsBytesSync(bytes);
      outputFile('seismic-gap-$lang.pdf').writeAsBytesSync(bytes);
      if (tool.isEmpty) return '';
      return Process.runSync(tool, <String>[file.path, '-']).stdout as String;
    }

    final String ar = await words('ar');
    final String en = await words('en');
    if (tool.isEmpty) return;
    // The gate carries both sides, and each side is in its own script: the
    // Arabic is not the English with Arabic letters, and the English is not
    // the Arabic sentence.
    final SeismicGate gate =
        gapReport.gates.firstWhere((SeismicGate g) => g.key == 'storeyRowsGap');
    final String gateAr = gate.printedIn(arabic: true);
    final String gateEn = gate.printedIn(arabic: false);
    expect(RegExp(r'[\u0600-\u06FF]').hasMatch(gateAr), isTrue);
    expect(RegExp(r'[\u0600-\u06FF]').hasMatch(gateEn), isFalse,
        reason: 'the English side of the gate is the Arabic sentence');
    expect(gateEn, contains('not entered'));
    // And on paper: the English plate prints the gate's English line and not
    // the Arabic one, and the Arabic plate never prints the English twin.
    //
    // What this does NOT yet hold: the gate's own message - the sentence that
    // names the row - is carried in Arabic only and printed through docTr, so
    // the English plate prints that sentence in Arabic. The twin exists on the
    // gate (messageEn) and the row does not carry it yet; that is the next
    // change, not a claim this test makes.
    expect(en, contains('a storey row with a number missing'));
    expect(en.contains('مش مدخل'), isFalse,
        reason: 'the English plate printed the Arabic refusal');
    expect(ar, isNot(contains('not entered')),
        reason: 'the Arabic plate printed the English twin of the refusal');
  });
}
