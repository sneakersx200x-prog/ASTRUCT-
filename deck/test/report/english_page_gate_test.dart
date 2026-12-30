import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_design.dart';
import 'package:astruct/engine/design/beam/continuous_beam.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/report/beam_report.dart';
import 'package:astruct/report/column_report.dart';
import 'package:astruct/report/footing_report.dart';
import 'package:astruct/report/report_build.dart';

import '../support/out.dart';
import '../fixtures/cover_fixture.dart';

/// The mirror of the Arabic-page gate: no Arabic on an English page.
///
/// The seismic sheet is the one this was written for. A row used to carry the
/// gate's sentence in Arabic alone and the plate printed it through docTrf,
/// which translates English into Arabic and leaves Arabic as it found it - so
/// the English page carried an Arabic refusal under an English heading. The row
/// now carries both sides and the plate picks its own, and this test holds each
/// plate to it from the text layer, not from the objects.
///
/// It runs over every sheet a project prints, because the fault is a routing
/// one: any row that holds a sentence in one language and is printed by both
/// plates shows it, and one sheet passing says nothing about the next.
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

  final Project project = Project(name: 'Nile building');
  final String tool = ((Process.runSync('sh', <String>[
    '-c',
    'command -v pdftotext || true',
  ]).stdout) as String).trim();

  /// The Arabic lines on an English sheet, the credit line aside.
  Future<List<String>> arabicOn(String name, Future<List<int>> pdf) async {
    final bytes = await pdf;
    final dir = Directory.systemTemp.createTempSync('astruct-en-$name');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/$name.pdf')
      ..writeAsBytesSync(bytes.map((int b) => b).toList());
    outputFile('$name-en.pdf').writeAsBytesSync(bytes.map((int b) => b).toList());
    if (tool.isEmpty) return const <String>[];
    final String words =
        Process.runSync(tool, <String>[file.path, '-']).stdout as String;
    final arabic = RegExp(r'[\u0600-\u06FF\uFE70-\uFEFF]');
    return words
        .split('\n')
        .where((String l) => arabic.hasMatch(l))
        // The credit line is his name in his own script on every sheet in both
        // languages: it is a signature, not a sentence of the page.
        .where((String l) => !l.contains('\u00a9'))
        .toList();
  }

  test('the seismic sheet: no Arabic on the English plate', () async {
    // A storey row with its live load missing: a gate fires, and the gate's
    // sentence is the one that used to reach the English page in Arabic.
    final Map<String, dynamic> blob =
        jsonDecode(encodeSeismicInput(_stated)) as Map<String, dynamic>;
    blob['storeys'] = <dynamic>[
      <dynamic>[3.2, 4200],
      <dynamic>[3.2, 4200, 1400],
    ];
    final SeismicInput gap = decodeSeismicInput(jsonEncode(blob))!;
    final SeismicReport report = SeismicActions.run(gap);
    final List<int> bytes = await ReportBuild.seismicSheet(
      lang: 'en',
      project: project,
      report: report,
      date: DateTime(2026, 12, 28),
    );
    expect(await arabicOn('seismic', Future<List<int>>.value(bytes)), isEmpty,
        reason: 'Arabic on the English seismic sheet');
    if (tool.isEmpty) return;
    final dir = Directory.systemTemp.createTempSync('astruct-en-seis');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/s.pdf')
      ..writeAsBytesSync(bytes.map((int b) => b).toList());
    final String words =
        Process.runSync(tool, <String>[file.path, '-']).stdout as String;
    // And the plate still prints what it is supposed to: the gate's own
    // sentence reaches the English page in English.
    expect(words, contains('not entered'));
    expect(words, isNot(contains('\u0645\u0634 \u0645\u062f\u062e\u0644')));
  });

  test('the footing sheet: no Arabic on the English plate', () async {
    final FootingsConfig config = FootingsConfig(
      qAllow: 200,
      foundingDepth: 1.5,
      fcu: 30,
      fy: 400,
      serviceRatio: 1.45,
      soilDensity: 18,
      concreteDensity: 25,
    );
    final FootingsDesign design = FootingsDesign(config, <FootingInput>[
      const FootingInput(
        code: 'F1',
        type: FootingType.interior,
        puKN: 1500,
        deadKN: null,
        columnBMm: 400,
        columnHMm: 400,
        mxKNm: 40,
        myKNm: 30,
      ),
    ]);
    expect(design.results, isNotEmpty, reason: design.refusal ?? 'no design');
    expect(
      await arabicOn(
        'footing',
        FootingSheet.pdf(
          lang: 'en',
          project: project,
          result: design.results.first,
          coverMm: config.coverMm,
          barDiaMm: config.footingBarMm,
        ),
      ),
      isEmpty,
      reason: 'Arabic on the English footing sheet',
    );
  });

  test('the column sheet: no Arabic on the English plate', () async {
    const ColumnsConfig config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
      fcu: 30,
      fy: 400,
      topEndCase: ColumnEndCase.two,
      bottomEndCase: ColumnEndCase.one,
    );
    final ColumnsDesign design = ColumnsDesign(config, <ColumnLocation>[
      const ColumnLocation(
        id: 1,
        xIndex: 0,
        yIndex: 0,
        type: ColumnType.interior,
        reactionKN: 1500,
        deadKN: null,
        baseDeadKN: null,
        mxKNm: 60,
        myKNm: 40,
      ),
    ]);
    expect(design.groups, isNotEmpty, reason: 'no column group');
    expect(
      await arabicOn(
        'column',
        ColumnSheet.pdf(
          lang: 'en',
          project: project,
          group: design.groups.first,
          coverMm: 40,
        ),
      ),
      isEmpty,
      reason: 'Arabic on the English column sheet',
    );
  });

  test('the slab sheet: no Arabic on the English plate', () async {
    const SlabInputs inputs = SlabInputs(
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
    expect(
      await arabicOn(
        'slab',
        ReportBuild.slabSheet(
          lang: 'en',
          project: project,
          inputs: inputs,
          panel: panel,
          date: DateTime(2026, 12, 28),
        ),
      ),
      isEmpty,
      reason: 'Arabic on the English slab sheet',
    );
  });

  test('the beam sheet: no Arabic on the English plate', () async {
    final BeamDesignInputs inputs = BeamDesignInputs(coverMm: testCoverMm, fcu: 30, fy: 400);
    final ContinuousBeamResult result =
        ContinuousBeam(<BeamSpan>[const BeamSpan(lengthM: 6, wKnm: 25)]).solve();
    final BeamDesign design = designBeamLine(result, inputs);
    expect(
      await arabicOn(
        'beam',
        BeamSheet.pdf(
          lang: 'en',
          project: project,
          design: design,
          result: result,
          inputs: inputs,
        ),
      ),
      isEmpty,
      reason: 'Arabic on the English beam sheet',
    );
  });
}
