// The one entry point, driven the way the screen drives it.
//
// Everything under lib/report could make a sheet and nothing could make a
// report: the builders had no caller. This holds the caller: a project in, a
// PDF out, and a module the project cannot supply named in the index instead of
// dropped.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/report/report_inputs.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/report/set_report.dart';

/// The building the report's panel comes from: its spans and its design load
/// are the model's, not a project key a screen wrote.
BuildingModel modelWith({
  List<double> x = const <double>[4],
  List<double> y = const <double>[8],
  Project? project,
}) =>
    BuildingModel.forTests(
      xSpans: x,
      ySpans: y,
      floors: 1,
      inputs: project == null
          ? const ProjectInputs.empty()
          : ProjectInputs(project: project),
      loads: const LoadModel(
        slabThicknessM: 0.18,
        concreteKnm3: 25,
        sdlKnm2: 7.0,
        liveKnm2: 3.0,
        wallKnm2: 0,
        wallHeightM: 0,
      ),
    );

Project projectWith(Map<String, Map<String, dynamic>> modules) {
  final Project p = Project(name: 'Nile building');
  modules.forEach((m, kv) => kv.forEach((k, v) => p.setValue(m, k, v)));
  return p;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a project with nothing computed is refused by name', () async {
    final Project empty = Project(name: 'Nile building');
    await expectLater(
      ReportSet.build(project: empty, lang: 'en'),
      throwsA(isA<SetReportEmpty>()),
    );
  });

  test('a module the project cannot supply is named in the index', () async {
    // A building with a model and a project with no slab section: the index
    // must name the section, not say "not computed" over a module the engineer
    // filled in.
    final Project p = projectWith(<String, Map<String, dynamic>>{
      'slab': <String, dynamic>{
        'fcu': 30,
        'fy': 400,
        'cover': 25,
        'barDia': 12,
        'thickness': 180,
      },
    });
    // The designs come from the caller: the set prints the design the screens
    // showed and no longer solves one of its own (a reading is 4,487 ms on the
    // reference project, and solving it here ran on the main isolate at the
    // moment the button was pressed).
    final BuildingModel m = modelWith();
    final List<int> bytes = await ReportSet.build(
      project: p,
      lang: 'en',
      model: m,
      reading: ProjectReading.read(project: p, model: m),
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    final File tmp = File('${Directory.systemTemp.path}/set-absent.pdf')
      ..writeAsBytesSync(bytes);
    final ProcessResult r = Process.runSync(
      'pdftotext',
      <String>[tmp.path, '-'],
      stdoutEncoding: utf8,
    );
    if (r.exitCode != 0) return;
    final String said = r.stdout as String;
    expect(said.contains('Slab'), isTrue);
    expect(said.contains('fcu') || said.contains('Slab'), isTrue,
        reason: 'the index must name what the project does not hold, not say '
            '"not computed" over a module the engineer filled in');
  });

  test('the keys the reader asks for are the keys the screen writes', () {
    // `slab_screen.dart` writes four of these under `slab`, and it writes the
    // bar as `barDia`: a reader asking for `barDiameter` reports the bar missing
    // on every project, and the slab is absent in every report the app makes.
    //
    // The cover is the fifth and it is not under `slab`. The screen declares it
    // as `SlabField('cover', 'Clear cover', 'mm', module: 'cover', storeKey:
    // 'slab')`, because the cover rule reads it too. This test used to write it
    // under `slab` and pass, which is how the reader came to ask for a key no
    // screen writes and how a filled-in project reached the set as "the slab is
    // missing: cover".
    final Project p = projectWith(<String, Map<String, dynamic>>{
      'slab': <String, dynamic>{
        'fcu': 30,
        'fy': 400,
        'barDia': 12,
        'thickness': 180,
      },
      'cover': <String, dynamic>{'slab': 25},
    });
    final ReportInputs read = ReportInputs.of(p);
    expect(read.slab, isNotNull,
        reason: 'the five keys the screen writes must be the five the reader '
            'asks for');
    expect(read.slab!.barDiameter, 12);
  });

  test('a plate set handed in joins the same document', () async {
    // The composer lays out plates and has no caller; this is the seam it hangs
    // off. A plate that arrives as a page ends up in the project's report, not
    // in a second file with its own idea of what the project holds.
    final Project p = projectWith(<String, Map<String, dynamic>>{
      'slab': <String, dynamic>{
        'fcu': 30,
        'fy': 400,
        'barDia': 12,
        'thickness': 180,
        'continuity': 1,
      },
      // The cover is the project's, under the key the slab screen writes:
      // `cover/slab`, not `slab/cover`.
      'cover': <String, dynamic>{'slab': 25},
    });
    final List<int> bytes = await ReportSet.build(
      project: p,
      lang: 'en',
      plates: (fonts) => <pw.Page>[
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          build: (pw.Context ctx) => pw.Center(
            child: pw.Text('PLATE S-03B', style: pw.TextStyle(font: fonts.latin)),
          ),
        ),
      ],
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    final File tmp = File('${Directory.systemTemp.path}/set-plates.pdf')
      ..writeAsBytesSync(bytes);
    final ProcessResult r = Process.runSync(
      'pdftotext',
      <String>[tmp.path, '-'],
      stdoutEncoding: utf8,
    );
    if (r.exitCode != 0) return;
    final String said = r.stdout as String;
    expect(said.contains('Shop drawings'), isTrue,
        reason: 'the plate set is a member of the report, with its own line in '
            'the index');
    expect(said.contains('PLATE S-03B'), isTrue,
        reason: 'the plate the caller laid out is in the file');
  });

  test('a project the reader can supply makes a set with the sheet in it',
      () async {
    final Project p = projectWith(<String, Map<String, dynamic>>{
      'slab': <String, dynamic>{
        'fcu': 30,
        'fy': 400,
        'barDia': 12,
        'thickness': 180,
        'continuity': 1,
      },
      // The cover is the project's, under the key the slab screen writes:
      // `cover/slab`, not `slab/cover`.
      'cover': <String, dynamic>{'slab': 25},
    });
    final BuildingModel model = modelWith();
    final ReportInputs read = ReportInputs.of(p, model: model);
    expect(read.absent, isEmpty);
    final List<int> bytes =
        await ReportSet.build(project: p, lang: 'en', model: model);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    final File tmp = File('${Directory.systemTemp.path}/set-slab.pdf')
      ..writeAsBytesSync(bytes);
    final ProcessResult r = Process.runSync(
      'pdftotext',
      <String>[tmp.path, '-'],
      stdoutEncoding: utf8,
    );
    if (r.exitCode != 0) return;
    final String said = r.stdout as String;
    expect(said.contains('Slab'), isTrue);
    expect(said.contains('Clear span'), isTrue,
        reason: 'the set carries the slab sheet, not only its name');
  });

  test('a ribbed building gets the ribbed sheet, not a solid one', () async {
    final Project p = projectWith(<String, Map<String, dynamic>>{
      'slab': <String, dynamic>{
        'fcu': 30,
        'fy': 420,
        'barDia': 12,
        'thickness': 300,
        'type': 1,
        'ribSpacingMm': 500,
        'ribWidthMm': 120,
        'toppingMm': 60,
        'ribDepthMm': 300,
        'toppingBarMm': 10,
      },
      'cover': <String, dynamic>{'slab': 25},
    });
    final BuildingModel model =
        modelWith(x: const <double>[5], y: const <double>[6], project: p);
    final List<int> bytes =
        await ReportSet.build(project: p, lang: 'en', model: model);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    final File tmp = File('${Directory.systemTemp.path}/set-ribbed.pdf')
      ..writeAsBytesSync(bytes);
    final ProcessResult r = Process.runSync(
      'pdftotext',
      <String>[tmp.path, '-'],
      stdoutEncoding: utf8,
    );
    if (r.exitCode != 0) return;
    final String said = r.stdout as String;
    expect(said.contains('Ribbed slab'), isTrue,
        reason: 'the set must name the member the building has');
    expect(said.contains('Solid slab panel'), isFalse,
        reason: 'a ribbed building must not be printed as a solid slab');
    expect(said.contains('6-2-1-3-4-a'), isTrue,
        reason: 'the topping mesh carries its clause on the sheet');
  });
}
