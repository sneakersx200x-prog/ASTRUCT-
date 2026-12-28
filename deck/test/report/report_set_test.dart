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

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/report_inputs.dart';
import 'package:astruct/report/report_set.dart';
import 'package:astruct/report/set_report.dart';
import 'package:astruct/engine/design/foundation/tie_beam_engine.dart';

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
    // The slab's five numbers and nothing else: the span and the load are what
    // the engine designs from, and the screen does not save them yet.
    final Project p = projectWith(<String, Map<String, dynamic>>{
      'slab': <String, dynamic>{
        'fcu': 30,
        'fy': 400,
        'cover': 25,
        'barDia': 12,
        'thickness': 180,
      },
    });
    final List<int> bytes = await ReportSet.build(project: p, lang: 'en');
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
    expect(said.contains('spanM'), isTrue,
        reason: 'the index must name what the project does not hold, not say '
            '"not computed" over a module the engineer filled in');
  });

  test('the keys the reader asks for are the keys the screen writes', () {
    // `slab_screen.dart` writes these five under `slab`, and it writes the bar
    // as `barDia`: a reader asking for `barDiameter` reports the bar missing on
    // every project, and the slab is absent in every report the app makes.
    final Project p = projectWith(<String, Map<String, dynamic>>{
      'slab': <String, dynamic>{
        'fcu': 30,
        'fy': 400,
        'cover': 25,
        'barDia': 12,
        'thickness': 180,
      },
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
        'cover': 25,
        'barDia': 12,
        'thickness': 180,
        'spanM': 4.0,
        'otherSpanM': 8.0,
        'wu': 12.5,
        'continuity': 1,
      },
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
        'cover': 25,
        'barDia': 12,
        'thickness': 180,
        'spanM': 4.0,
        'otherSpanM': 8.0,
        'wu': 12.5,
        'continuity': 1,
      },
    });
    final ReportInputs read = ReportInputs.of(p);
    expect(read.absent, isEmpty);
    final List<int> bytes = await ReportSet.build(project: p, lang: 'en');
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
  tieBeamMemberTests();
}

// The tie beam sheet joins the report when the caller hands over the design.
//
// The test counts pages and reads the index, not the sheet: a sheet that exists
// and is not in the document is the failure this file is for.
void tieBeamMemberTests() {
  Project slabProject() => projectWith(<String, Map<String, dynamic>>{
        'slab': <String, dynamic>{
          'fcu': 30,
          'fy': 400,
          'cover': 25,
          'barDia': 12,
          'thickness': 180,
        },
      });

  TieBeamDesign ties() => designTieBeams(
        <TieBeamPoint>[
          for (final (int i, int j) in <(int, int)>[(0, 0), (1, 0)])
            TieBeamPoint(
              column: 'C${i + 1}',
              i: i,
              j: j,
              xM: i * 5.0,
              yM: 0,
              footingWidthM: 2.2,
              footingLengthM: 2.2,
            ),
        ],
        config: const TieBeamConfig(
          fcu: 30,
          fy: 400,
          widthMm: 250,
          depthMm: 500,
        ),
      );

  test('the ties join the report, and the page count says so', () async {
    final Project p = slabProject();
    final List<int> without = await ReportSet.build(project: p, lang: 'en');
    final List<int> withTies =
        await ReportSet.build(project: p, lang: 'en', ties: ties());
    final File a = File('${Directory.systemTemp.path}/set-no-ties.pdf')
      ..writeAsBytesSync(without);
    final File b = File('${Directory.systemTemp.path}/set-ties.pdf')
      ..writeAsBytesSync(withTies);
    String? textOf(File f) {
      final ProcessResult r = Process.runSync('pdftotext', <String>['-layout', f.path, '-']);
      return r.exitCode == 0 ? r.stdout as String : null;
    }

    final String? before = textOf(a);
    final String? after = textOf(b);
    if (before == null || after == null) return;
    final int pagesBefore = '\f'.allMatches(before).length;
    final int pagesAfter = '\f'.allMatches(after).length;
    // ignore: avoid_print
    print('pages: $pagesBefore without ties, $pagesAfter with');
    expect(pagesAfter, greaterThan(pagesBefore),
        reason: 'the tie sheet did not reach the document');
    expect(after, contains('T1'),
        reason: 'the tie sheet is in the document but prints no run');
  });
}
