import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_drawings.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/report/report_build.dart';
import 'package:astruct/report/stair_report.dart';

/// The stair sheet: the three statements of a scale held against each other.
///
/// A sheet can lie about its scale in three ways - the label beside the view,
/// the transform that draws the geometry, and the bar a reader measures with -
/// and each one can be right on its own while the sheet is wrong. So the test
/// does not check that a scale exists: it checks that the three agree, from the
/// one object they are all read from, and then that the page they make is a real
/// PDF with vector lines on it and no raster.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The S-09 stair: 18 risers, going 297, width 1100, waist 150, cover 35.
  const space = StairSpaceInput(
    floorHeightMm: 3000.6,
    openingLengthMm: 4900,
    openingWidthMm: 2300,
    stairWidthMm: 1100,
  );
  const base = StairInput(fy: 400, fcu: 25, coverMm: 35);
  final solved = StairSpaceSolver.solve(space);
  final detail = StairDetailer.detail(
    spaceInput: space,
    base: base,
    space: solved,
  );
  final sheets = StairDrawing.sheets(detail);
  final project = Project(name: 'Test building');

  test('every view prints at a drafting scale, and the label is that scale',
      () {
    final layout = StairSheetLayout.choose(
      sheets,
      maxWidth: 519,
      maxHeight: 200,
    );
    expect(layout.views.length, 3);
    for (final v in layout.views) {
      expect(kStairScaleLadder, contains(v.denominator),
          reason: '${v.view.title} must print at a drafting scale');
      expect(v.label, '1:${v.denominator}');
      // The label is not a caption written beside a drawing that went its own
      // way: the label is the denominator of the transform.
      expect(v.ptPerMm, closeTo(72 / 25.4 / v.denominator, 1e-12));
      expect(v.paperMmPerStairMm, closeTo(1 / v.denominator, 1e-12));
    }
  });

  test('the drawn length of a known line is its own length at the stated scale',
      () {
    final layout = StairSheetLayout.choose(
      sheets,
      maxWidth: 519,
      maxHeight: 200,
    );
    for (final v in layout.views) {
      // The longest segment in the view: its length in the stair's own
      // millimetres, and the length it takes on the paper.
      var longestMm = 0.0;
      for (final s in v.view.segs) {
        final dx = s.b.x - s.a.x, dy = s.b.y - s.a.y;
        longestMm = math.max(longestMm, math.sqrt(dx * dx + dy * dy));
      }
      expect(longestMm, greaterThan(100),
          reason: '${v.view.title} must have real geometry to measure');
      final drawnPt = longestMm * v.ptPerMm;
      // What a reader with a rule would measure, and what the sheet says.
      final measuredMm = drawnPt / (72 / 25.4);
      expect(measuredMm, closeTo(longestMm / v.denominator, 1e-9));
    }
  });

  test('the bar is drawn at the same scale as the view it sits under', () {
    final layout = StairSheetLayout.choose(
      sheets,
      maxWidth: 519,
      maxHeight: 200,
    );
    for (final v in layout.views) {
      // The bar's length on the paper, divided by the view's own transform,
      // must give back the metres it is labelled with.
      final metresFromBar = v.barPt / v.ptPerMm / 1000;
      expect(metresFromBar, closeTo(v.barMetres, 1e-12),
          reason: '${v.view.title}: the bar and the drawing must be one scale');
      // A bar labelled with a number nobody can read off is not a bar.
      expect(v.barMetres, anyOf(0.25, 0.5, 1.0, 2.0, 5.0));
      // And it must fit inside the view it belongs to.
      expect(v.barPt, lessThan(v.widthPt));
    }
  });

  test('on A3 landscape the views print at the scales the sheet wants', () {
    // 420 x 297 mm landscape less the shell's margins: what the A3 drawing page
    // will hand the layout once the shell takes its page format as a parameter.
    // This is the test that says the scales came back, not the eye.
    const mm = 2.834645669;
    final layout = StairSheetLayout.choose(
      sheets,
      maxWidth: 400 * mm,
      maxHeight: 200 * mm,
    );
    expect(
      [for (final v in layout.views) v.denominator],
      [20, 25, 10],
      reason: 'A3 must carry the side view at 1:20, the plan at 1:25 and the '
          'detail at 1:10 - a coarser one means the page still cannot hold it',
    );
  });

  test('a view that cannot fit refuses by name instead of shrinking', () {
    // The guard has to bite: 20 pt wide is narrower than any drafting scale
    // allows for a 5 m stair, and the sheet must say so rather than print the
    // view at a scale no label names.
    expect(
      () => StairSheetLayout.choose(sheets, maxWidth: 20, maxHeight: 20),
      throwsA(isA<StateError>().having(
        (e) => e.message,
        'message',
        allOf(contains('does not fit'), contains('1:100')),
      )),
    );
  });

  test('the stair sheet is a real one-page A4 PDF, drawn and not pictured',
      () async {
    final bytes = await ReportBuild.stairSheet(
      lang: 'en',
      project: project,
      detail: detail,
      compress: false,
      date: DateTime(2026, 12, 27),
    );
    File('/tmp/astruct-stair-en.pdf').writeAsBytesSync(bytes);
    final text = latin1.decode(bytes);

    expect(text.startsWith('%PDF-'), isTrue);
    expect(text.trimRight().endsWith('%%EOF'), isTrue);
    // Two sheets: the schedule and the drawings. A stair does not fit the
    // slab's one-page shape, and the shell refuses the overflow rather than
    // pushing rows off the paper.
    expect(RegExp(r'/Type\s*/Page[^s]').allMatches(text).length, 2);
    expect(text.contains('/MediaBox[0 0 595.27'), isTrue);
    expect('/FontFile2'.allMatches(text).length, greaterThanOrEqualTo(2));

    // Vector lines, not a picture of lines: the views are strokes on the page.
    final strokes =
        RegExp(r'(?<![A-Za-z])l(?![A-Za-z])').allMatches(text).length;
    expect(strokes, greaterThan(120),
        reason: 'three views of a stair must be drawn, not described');
    expect(text.contains('/Subtype/Image'), isFalse);

    // The numbers on the sheet are the engine's.
    final doc = StairReport(
      lang: 'en',
      project: project,
      detail: detail,
      date: DateTime(2026, 12, 27),
    );
    final values = [
      for (final s in doc.sections)
        for (final r in s.rows) r.value,
    ];
    expect(values, contains('${solved.totalRisers}'));
    expect(values, contains(detail.ldMm.toStringAsFixed(0)));
    expect(doc.verdictWord, isNot('REVIEW'));
  });
}
