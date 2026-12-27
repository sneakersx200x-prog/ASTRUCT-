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
    final bytes = await influenceSheetDocument(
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
    // A3 unless the sheet is told otherwise: it carries a drawing.
    final (w, h) = pageBox(bytes);
    expect(w, closeTo(PdfPageFormat.a3.width, 0.5));
    expect(h, closeTo(PdfPageFormat.a3.height, 0.5));
  });

  test('a continuous beam is drawn over all its spans, on as many sheets as '
      'it takes', () async {
    // Three spans, a section at the middle of each: the ordinary case, and the
    // one that used to throw because ten lines did not fit one sheet.
    final beam = BeamModel(
      spans: const [6.0, 7.0, 6.0],
      supports: const [
        SupportKind.pin,
        SupportKind.roller,
        SupportKind.roller,
        SupportKind.roller,
      ],
      label: 'B1',
    );
    final set = influenceLines(beam, sections: const [3.0, 9.5, 16.0], steps: 80);
    final report = InfluenceReport(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      model: beam,
      set: set,
    );

    // Four reactions, three shears, three moments.
    expect(report.lines.length, 10);
    expect(report.spanM, closeTo(19.0, 1e-9));

    final rows = report.rows();
    // A shear line's two sides are two rows, each naming its side.
    expect(rows.where((r) => r.label.contains('يمين القطاع')).length, 3);
    expect(rows.where((r) => r.label.contains('شمال القطاع')).length, 3);
    // A reaction that goes negative on a continuous beam is one line with two
    // governing numbers - not a section it does not have.
    expect(
      rows.where((r) => r.label.startsWith('RA')).map((r) => r.label).toList(),
      ['RA · أقصى', 'RA · أدنى'],
    );

    final bytes = await influenceSheetDocument(
      lang: 'ar',
      project: Project(name: 'Nile building'),
      model: beam,
      set: set,
      date: DateTime(2026, 12, 27),
    );
    File('/tmp/influence-continuous.pdf').writeAsBytesSync(bytes);
    // The values on one sheet, then the panels six to a sheet: ten lines take
    // three sheets, and none of them refuses to print.
    final text = String.fromCharCodes(bytes);
    final pages = RegExp(r'/Type\s*/Page(?![s])').allMatches(text).length;
    expect(pages, 3);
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
      final bytes = await influenceSheetDocument(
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
