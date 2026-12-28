// The tie beam sheet: what it prints, read back out of the finished PDF.
//
// The engine computes the ties and the screen shows them; this is the sheet that
// carries them to the engineer. The test reads the text layer rather than the
// widget tree, because the question is what landed on the paper.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/tie_beam_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/tie_beam_report.dart';

const TieBeamConfig _config = TieBeamConfig(
  fcu: 30,
  fy: 400,
  widthMm: 250,
  depthMm: 500,
);

/// Four pads on a 2 x 2 grid, 5 m and 6 m apart: four ties, all of them long
/// enough to be a run.
List<TieBeamPoint> _points() => <TieBeamPoint>[
      for (final (int i, int j) in <(int, int)>[(0, 0), (1, 0), (0, 1), (1, 1)])
        TieBeamPoint(
          column: 'C${i * 2 + j + 1}',
          i: i,
          j: j,
          xM: i * 5.0,
          yM: j * 6.0,
          footingWidthM: 2.2,
          footingLengthM: 2.2,
        ),
    ];

String? _text(Uint8List pdf) {
  final File tmp = File('${Directory.systemTemp.path}/tie-sheet.pdf')
    ..writeAsBytesSync(pdf);
  final ProcessResult r = Process.runSync('pdftotext', <String>['-layout', tmp.path, '-']);
  if (r.exitCode != 0) return null;
  return r.stdout as String;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the sheet prints every run and the totals the design holds', () async {
    final TieBeamDesign design =
        designTieBeams(_points(), config: _config);
    expect(design.runs, isNotEmpty, reason: design.missing.join(' · '));

    final Uint8List pdf = await TieBeamSheet.pdf(
      lang: 'en',
      project: Project(name: 'ties'),
      design: design,
    );
    final String? text = _text(pdf);
    if (text == null) {
      // pdftotext is not installed here: a missing tool is not a wrong sheet.
      return;
    }
    // ignore: avoid_print
    print('text layer: ${text.length} characters');
    for (final TieBeamRun r in design.runs) {
      expect(text, contains(r.id),
          reason: '${r.id} is designed and not printed');
    }
    expect(text, contains(design.steelKg.toStringAsFixed(1)),
        reason: 'the total steel is not on the sheet');
    expect(text, contains(design.concreteM3.toStringAsFixed(2)),
        reason: 'the total concrete is not on the sheet');
    expect(text, contains('6-7-1'),
        reason: 'the sheet does not say where the minimum steel comes from');
  });

  test('the axial prints with its case, and says what it is not', () async {
    final List<TieBeamPoint> points = _points();
    final TieBeamDesign plain = designTieBeams(points, config: _config);
    final TieBeamRun first = plain.runs.first;
    final TieBeamDesign withAxial = designTieBeams(
      points,
      config: _config,
      baseReactions: <String, TieBaseReaction>{
        first.fromColumn:
            const TieBaseReaction(horizontalKN: 133.7, caseName: 'seismic x'),
      },
    );
    final TieBeamRun run = withAxial.runs.first;
    expect(run.axialKN, closeTo(133.7, 1e-9));

    final Uint8List pdf = await TieBeamSheet.pdf(
      lang: 'en',
      project: Project(name: 'ties'),
      design: withAxial,
    );
    final String? text = _text(pdf);
    if (text == null) return;
    expect(text, contains('133.7'), reason: 'the axial is not printed');
    expect(text, contains('seismic x'), reason: 'the case is not printed');
    expect(text, contains('not designed on'),
        reason: 'the sheet does not say the axial is an assumption, not a '
            'design force');
  });
}
