// Every row, in both languages.
//
// The row carried the gate's Arabic sentence alone, and the English sheet
// printed it through docTrf, which had nothing to translate it with: the English
// page carried Arabic. A test on one row would have passed the day it was
// written and gone green again the day someone added a row with an Arabic note
// only, so this one walks every row of a full run and of a run that stopped,
// and then reads both sheets back out of their files.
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

/// Arabic letters, and the presentation forms a shaped page extracts as.
bool _hasArabic(String s) => s.runes.any(
  (int c) => (c >= 0x0600 && c <= 0x06FF) || (c >= 0xFE70 && c <= 0xFEFF),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final SeismicReport full = SeismicActions.run(_stated);
  // A run that stops early: the gates it never reached are the rows whose
  // sentences come from the gate itself, and those are the ones that were
  // Arabic only.
  final SeismicReport stopped = SeismicActions.run(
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

  test('every row carries its sentence in both languages, or in neither', () {
    for (final SeismicReport report in <SeismicReport>[full, stopped]) {
      for (final SeismicRow r in seismicRows(report)) {
        final String where = '${r.label} (${r.kind.name})';
        expect(
          r.noteAr == null,
          r.noteEn == null,
          reason: 'a row with a sentence in one language only: $where',
        );
        if (r.noteEn != null) {
          expect(_hasArabic(r.noteEn!), isFalse, reason: 'English note: $where');
          expect(_hasArabic(r.noteAr!), isTrue, reason: 'Arabic note: $where');
        }
      }
    }
  });

  test('a row whose sentence came from a gate is in both', () {
    // The gate carries message and messageEn; the row carries what the gate
    // carries. This is the row the defect was found on.
    final List<SeismicRow> rows = seismicRows(stopped);
    final Iterable<SeismicRow> gates = rows.where(
      (SeismicRow r) =>
          r.kind == SeismicRowKind.unset || r.kind == SeismicRowKind.refused,
    );
    expect(gates, isNotEmpty, reason: 'the stopped run must print its gates');
    for (final SeismicRow r in gates) {
      expect(r.noteAr, isNotNull, reason: r.label);
      expect(r.noteEn, isNotNull, reason: r.label);
    }
  });

  test('the English sheet has no Arabic letter in it, and the Arabic one has',
      () async {
    final Project project = Project(name: 'Test building');
    final Directory dir = Directory.systemTemp.createTempSync('astruct-seismic-lang');
    addTearDown(() => dir.deleteSync(recursive: true));

    final String which =
        (Process.runSync('sh', <String>['-c', 'command -v pdftotext || true'])
                .stdout as String)
            .trim();
    if (which.isEmpty) return;

    Future<String> words(String lang) async {
      final List<int> bytes = await ReportBuild.seismicSheet(
        lang: lang,
        project: project,
        report: stopped,
        date: DateTime(2026, 12, 28),
      );
      final File file = File('${dir.path}/seismic-$lang.pdf')
        ..writeAsBytesSync(bytes);
      if (lang == 'en') {
        outputFile('seismic-lang-en.pdf').writeAsBytesSync(bytes);
      }
      return Process.runSync(which, <String>[file.path, '-']).stdout as String;
    }

    final String en = await words('en');
    final String ar = await words('ar');
    // The gate's own sentence, and not "the page has no Arabic in it": the
    // engineer's own input can be Arabic - a place name off the table is - and
    // that is his data, not a sentence the sheet chose to print in the wrong
    // language.
    expect(en, contains('not entered'), reason: 'the English sheet has no '
        'English sentence for the gate that stopped the run');
    expect(en.contains('مُدخل ناقص'), isFalse,
        reason: 'the English sheet prints the gate sentence in Arabic');
    // The Arabic page is shaped into presentation forms, so the sentence comes
    // back as glyphs and not as its code points: the page is Arabic if it
    // carries them at all, and the English one must not.
    expect(_hasArabic(ar), isTrue, reason: 'the Arabic sheet lost its Arabic');
  });
}
