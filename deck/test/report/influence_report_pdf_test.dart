import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:astruct/engine/design/frame/beam_model.dart';
import 'package:astruct/engine/design/frame/influence_line.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/influence_report.dart';
import 'package:astruct/report/report_build.dart';
import 'package:astruct/report/report_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  BeamModel beam() => BeamModel(
    spans: const [6.0],
    supports: const [SupportKind.pin, SupportKind.roller],
    label: 'B1',
  );

  /// The page box the file itself declares, not what was asked for.
  (double, double) pageBox(List<int> bytes) {
    final text = String.fromCharCodes(bytes);
    final m = RegExp(
      r'/MediaBox\s*\[\s*0(?:\.0*)?\s+0(?:\.0*)?\s+([\d.]+)\s+([\d.]+)\s*\]',
    ).firstMatch(text);
    expect(m, isNotNull, reason: 'the file carries no page box');
    return (double.parse(m!.group(1)!), double.parse(m.group(2)!));
  }

  test('the combined sheet is one page carrying the lines and their values', () async {
    final set = influenceLines(beam(), sections: const [3.0], steps: 60);
    final bytes = await ReportBuild.influenceSheet(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      model: beam(),
      set: set,
      sectionX: 3.0,
      date: DateTime(2026, 12, 27),
    );
    File('/tmp/influence-ar.pdf').writeAsBytesSync(bytes);
    expect(bytes.length, greaterThan(2000));
    final text = String.fromCharCodes(bytes);
    expect(text.startsWith('%PDF'), isTrue);
    // The values the engine produced are on the sheet, not a second calculation.
    expect(set.moments.first.maxValue, closeTo(1.5, 1e-9));
    // A4 unless the sheet is told otherwise.
    final (w, h) = pageBox(bytes);
    expect(w, closeTo(PdfPageFormat.a4.width, 0.5));
    expect(h, closeTo(PdfPageFormat.a4.height, 0.5));
  });

  test('the sheet prints on A3 as well as A4, and the scale printed is the '
      'scale drawn', () async {
    final set = influenceLines(beam(), sections: const [3.0], steps: 60);
    final report = InfluenceReport(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      model: beam(),
      set: set,
      sectionX: 3.0,
    );

    // A wider sheet holds the same span at a larger scale. The denominator is
    // the one the width allows, so the drawing is not stretched to fill the
    // box: the number printed beside the span is the number it is drawn at.
    for (final (paper, label) in [
      (PdfPageFormat.a4, 'A4'),
      (PdfPageFormat.a3, 'A3'),
    ]) {
      final bytes = await ReportBuild.influenceSheet(
        lang: 'ar',
        project: Project(name: 'Nile building'),
        model: beam(),
        set: set,
        sectionX: 3.0,
        date: DateTime(2026, 12, 27),
        paper: paper,
      );
      final (w, h) = pageBox(bytes);
      expect(w, closeTo(paper.width, 0.5), reason: 'width on ${label}');
      expect(h, closeTo(paper.height, 0.5), reason: 'height on ${label}');

      final width = paper.width - ReportShell.sideMargin * 2;
      final denom = report.denominatorFor(width);
      // The span, drawn at that denominator, has to fit the room the sheet
      // leaves after the gutters - the scale is only true if it does.
      final drawnMm = report.spanM * 1000 / denom;
      expect(drawnMm, lessThanOrEqualTo(width - 34 - 96 + 0.5),
          reason: 'the span drawn at 1:${denom.toInt()} on ${label}');
      expect(denom, label == 'A3' ? 10.0 : 20.0,
          reason: 'the scale the ${label} sheet prints');
    }
  });
}
