// The stair sheet: every view at its printed scale, and every view inside the
// sheet at it.
//
// A view fitted to whatever box it is given has a different scale on every
// sheet, so the scale cannot be written on the paper honestly. The scales are
// fixed here, and the check is the drawn extent against the sheet's margin box.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_drawings.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/painters/drawing_scale.dart';
import 'package:astruct/painters/stair_view_painter.dart';
import 'package:astruct/theme/tokens.dart';

StairSheets _sheets() {
  const StairSpaceInput space = StairSpaceInput();
  final StairDetail d = StairDetailer.detail(
    spaceInput: space,
    base: const StairInput(fy: 400, fcu: 25, coverMm: 20),
    space: StairSpaceSolver.solve(space),
  );
  return StairDrawing.sheets(d);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every view fits the A3 sheet at the scale it prints', () {
    final double w = DrawingScale.pxForMm(DrawingScale.a3WidthMm);
    final double h = DrawingScale.pxForMm(DrawingScale.a3HeightMm);
    const double marginMm = 10;
    final double margin = DrawingScale.pxForMm(marginMm);

    for (final StairView v in _sheets().all) {
      final PaperScale scale = stairSheetScale(v);
      final DrawingScale sheet = DrawingScale.onSheet(
        widthMm: DrawingScale.a3WidthMm,
        px: w,
        scale: scale,
      );
      final StairViewPainter p = StairViewPainter(
        view: v,
        t: AppTokens.dark,
        paper: sheet,
        labelStyle: const TextStyle(fontFamily: 'Roboto'),
      );
      p.paint(Canvas(ui.PictureRecorder()), Size(w, h));

      // The extent the view takes on paper, from the model's own numbers and
      // the scale it prints at.
      double minX = double.infinity, maxX = -double.infinity;
      double minY = double.infinity, maxY = -double.infinity;
      for (final SheetSeg s in v.segs) {
        minX = s.a.x < minX ? s.a.x : minX;
        maxX = s.a.x > maxX ? s.a.x : maxX;
        minY = s.a.y < minY ? s.a.y : minY;
        maxY = s.a.y > maxY ? s.a.y : maxY;
      }
      final double paperW = (maxX - minX) * scale.paperPerModel;
      final double paperH = (maxY - minY) * scale.paperPerModel;
      expect(
        paperW,
        lessThanOrEqualTo(DrawingScale.a3WidthMm - 2 * marginMm),
        reason: '${v.title} at ${scale.label} is $paperW mm wide',
      );
      expect(
        paperH,
        lessThanOrEqualTo(DrawingScale.a3HeightMm - 2 * marginMm),
        reason: '${v.title} at ${scale.label} is $paperH mm tall',
      );
      // And the sheet prints that scale, not one it worked out.
      expect(sheet.scaleLabel, scale.label);
      expect(margin, greaterThan(0));
    }
  });

  test('the five views fit one A3 sheet in the rows they are laid on', () {
    // The packing, checked: each row's widths add up inside the sheet, and the
    // rows' heights add up inside the margin box. The scales are the coarsest
    // trade scales that pass - found by trying them, not by eye.
    const double sheetW = DrawingScale.a3WidthMm - 2 * 10;
    const double sheetH = DrawingScale.a3HeightMm - 2 * 10;
    const double gap = 6;

    final Map<String, StairView> byTitle = <String, StairView>{
      for (final StairView v in _sheets().all) v.title: v,
    };
    final List<String> seen = <String>[];
    double totalH = 0;

    for (final List<String> row in kStairSheetRows) {
      double rowW = 0, rowH = 0;
      for (final String title in row) {
        final StairView v = byTitle[title]!;
        seen.add(title);
        final PaperScale scale = stairSheetScale(v);
        double minX = double.infinity, maxX = -double.infinity;
        double minY = double.infinity, maxY = -double.infinity;
        for (final SheetSeg s in v.segs) {
          minX = s.a.x < minX ? s.a.x : minX;
          maxX = s.a.x > maxX ? s.a.x : maxX;
          minY = s.a.y < minY ? s.a.y : minY;
          maxY = s.a.y > maxY ? s.a.y : maxY;
        }
        final double w = (maxX - minX) * scale.paperPerModel;
        final double h = (maxY - minY) * scale.paperPerModel;
        rowW += (rowW == 0 ? 0 : gap) + w;
        rowH = h > rowH ? h : rowH;
      }
      expect(rowW, lessThanOrEqualTo(sheetW), reason: 'row ${row.join(' + ')}');
      totalH += (totalH == 0 ? 0 : gap) + rowH;
    }

    expect(seen.length, kStairSheetScales.length,
        reason: 'every view is on a row, and none twice');
    expect(totalH, lessThanOrEqualTo(sheetH), reason: 'the rows stack');
  });

  test('the composer places every view inside the sheet', () {
    // The packing test works on the geometry's own numbers; this one reads the
    // cells the painter actually lays out, so a change to the rows or the gap
    // cannot slip past it.
    final StairSheetPainter painter = StairSheetPainter(
      sheets: _sheets(),
      t: AppTokens.dark,
      title: const SheetTitle(
        project: 'ASTRUCT - sample',
        sheetNumber: 1,
        sheetCount: 1,
        date: '2026-12-27',
        scales: '1:30 / 1:10 / 1:5',
      ),
    );
    final List<StairSheetCell> cells = painter.layout(DrawingScale.a3WidthMm);
    expect(cells.length, 5);
    for (final StairSheetCell c in cells) {
      expect(c.leftMm, greaterThanOrEqualTo(10 - 1e-9), reason: c.view.title);
      expect(c.topMm, greaterThanOrEqualTo(10 - 1e-9), reason: c.view.title);
      expect(c.rightMm, lessThanOrEqualTo(DrawingScale.a3WidthMm - 10 + 1e-9),
          reason: c.view.title);
      expect(c.bottomMm, lessThanOrEqualTo(DrawingScale.a3HeightMm - 10 + 1e-9),
          reason: c.view.title);
      // And the scale it is placed at is the one it prints.
      expect(c.scale, stairSheetScale(c.view));
    }
  });

  test('what each painter draws stays inside the cell it was given', () {
    // The cell is measured by the composer, and a cell measured right proves
    // nothing about what was drawn in it: the first composed sheet had every
    // cell inside the margin and the plan's grid running past its neighbour.
    // So the painter reports the ink it laid down and this holds the ink, not
    // the box, to the cell.
    final StairSheetPainter painter = StairSheetPainter(
      sheets: _sheets(),
      t: AppTokens.dark,
      title: const SheetTitle(
        project: 'ASTRUCT - sample',
        sheetNumber: 1,
        sheetCount: 1,
        date: '2026-12-27',
        scales: '1:30 / 1:10 / 1:5',
      ),
    );
    final double pxPerMm = DrawingScale.pxForMm(1);
    final List<StairSheetCell> cells = painter.layout(DrawingScale.a3WidthMm);
    for (final StairSheetCell c in cells) {
      final double pw = c.widthMm * pxPerMm;
      final double ph = c.heightMm * pxPerMm;
      final StairViewPainter vp = StairViewPainter(
        view: c.view,
        t: AppTokens.dark,
        paper: DrawingScale.onSheet(
          widthMm: c.widthMm,
          px: pw,
          scale: c.scale,
        ),
        frameMarginMm: 0,
        labelStyle: const TextStyle(fontFamily: 'Roboto'),
      );
      vp.paint(Canvas(ui.PictureRecorder()), Size(pw, ph));

      // Every dimension that was drawn reaches the drawing at both ends: on an
      // entity, or on a witness line. Zero distance, not close - a builder cuts
      // to a dimension, so one end in the air is a wrong cut.
      final List<List<Offset>> guides = <List<Offset>>[
        ...vp.paintedLines,
        ...vp.paintedWitnesses,
      ];
      // Every dimension that was drawn is about something inside the view.
      //
      // The distinction that makes this test usable: a dimension measures
      // inside the entity, and the dimension line itself may sit outside it -
      // that is what the offset is for. So the check is on the measured points,
      // not on the line the number is printed on.
      final Rect? solid = vp.solidBounds;
      expect(solid, isNotNull, reason: c.view.title);
      for (final List<Offset> target in vp.paintedDimTargets) {
        expect(solid!.inflate(pxPerMm * 2).contains(target[0]), isTrue,
            reason: '${c.view.title}: a dimension measures outside the drawing '
                'at ${target[0]}');
        expect(solid.inflate(pxPerMm * 2).contains(target[1]), isTrue,
            reason: '${c.view.title}: a dimension measures outside the drawing '
                'at ${target[1]}');
      }
      for (final List<Offset> dim in vp.paintedDims) {
        expect(_onAnyLine(dim[0], guides), isTrue,
            reason: '${c.view.title}: a dimension ends on empty paper at '
                '${dim[0]}');
        expect(_onAnyLine(dim[1], guides), isTrue,
            reason: '${c.view.title}: a dimension ends on empty paper at '
                '${dim[1]}');
      }
      // And a dimension with nothing to measure is not drawn at all, rather
      // than drawn from a number to a guess.
      for (final String dropped in vp.droppedDims) {
        expect(dropped, isNotEmpty);
      }

      final Rect? ink = vp.paintedBounds;
      expect(ink, isNotNull, reason: '${c.view.title} drew nothing');
      const double tol = 1.0;
      expect(ink!.left, greaterThanOrEqualTo(-tol), reason: c.view.title);
      expect(ink.top, greaterThanOrEqualTo(-tol), reason: c.view.title);
      expect(ink.right, lessThanOrEqualTo(pw + tol),
          reason: '${c.view.title} draws ${ink.right.toStringAsFixed(1)} pt '
              'wide in a ${pw.toStringAsFixed(1)} pt cell');
      expect(ink.bottom, lessThanOrEqualTo(ph + tol),
          reason: '${c.view.title} draws ${ink.bottom.toStringAsFixed(1)} pt '
              'deep in a ${ph.toStringAsFixed(1)} pt cell');
      // Every leader comes off a line the drawing actually has: zero distance,
      // not close. A leader that ends in the air sends a builder looking for a
      // bar that is not there.
      for (final List<Offset> leader in vp.paintedLeaders) {
        final bool onLine = vp.paintedLines.any(
          (List<Offset> l) => _distanceToSegment(leader[0], l[0], l[1]) < 1e-6,
        );
        expect(onLine, isTrue,
            reason: '${c.view.title}: a leader starts on empty paper at '
                '${leader[0]}');
      }
      // A dimension is a claim about where two things are, and a builder cuts
      // to it: both of its ends have to reach something the drawing really has.
      for (final String dropped in vp.droppedDims) {
        // Not a failure on its own - a dimension with nothing to measure is
        // correctly not drawn - but it is recorded, so a sheet that quietly
        // lost its numbers can be counted instead of argued about.
        expect(dropped, isNotEmpty);
      }
      for (final Rect r in vp.paintedLabelRects) {
        expect(r.left, greaterThanOrEqualTo(-tol), reason: c.view.title);
        expect(r.right, lessThanOrEqualTo(pw + tol),
            reason: '${c.view.title}: a label runs past the cell');
      }
    }
  });

  test('the title block is one number, and it is the one the sheet used', () {
    // The floor that came down from 150 to 112 taught the pattern: one number,
    // read by the layout, compared by the test. A title block that shrinks to
    // make a sheet fit is the same move, so the number it shrinks from is here
    // and the layout has to be using it.
    final StairSheetPainter painter = StairSheetPainter(
      sheets: _sheets(),
      t: AppTokens.dark,
      title: const SheetTitle(
        project: 'ASTRUCT - sample',
        sheetNumber: 1,
        sheetCount: 1,
        date: '2026-12-27',
        scales: '1:30 / 1:10 / 1:5',
      ),
    );
    expect(painter.titleBlockMm, DrawingScale.mmOfPt(kTitleBlockPt));
    // 80 pt of paper, on a sheet whose views have 45.8 mm of room under them.
    expect(painter.titleBlockMm, lessThanOrEqualTo(45.8));

    // And the views are packed above it, not over it.
    final List<StairSheetCell> cells = painter.layout(DrawingScale.a3WidthMm);
    final double foot =
        DrawingScale.a3HeightMm - 10 - painter.titleBlockMm;
    for (final StairSheetCell c in cells) {
      expect(c.bottomMm, lessThanOrEqualTo(foot + 1e-6), reason: c.view.title);
    }
  });

  test('the title block carries every field, however small it gets', () {
    // A smaller title block is a decision; an emptier one is a fault. The five
    // fields are the ones a sheet is filed by, and each of them is held here -
    // so dropping one to make room fails this test, whatever the sheet does.
    const SheetTitle full = SheetTitle(
      project: 'ASTRUCT - sample',
      sheetNumber: 1,
      sheetCount: 1,
      date: '2026-12-27',
      scales: '1:30 / 1:10 / 1:5',
    );
    expect(full.missingField, isNull);
    expect(full.fields.keys.toList(), kTitleBlockFields);
    for (final String k in kTitleBlockFields) {
      expect(full.fields[k]!.trim(), isNotEmpty, reason: k);
    }
    // A block with a field left empty says which one, rather than looking
    // complete on the paper.
    const SheetTitle missing = SheetTitle(
      project: 'ASTRUCT - sample',
      sheetNumber: 0,
      sheetCount: 3,
      date: '2026-12-27',
      scales: '1:30 / 1:10 / 1:5',
    );
    expect(missing.missingField, 'SHEET');
  });

  test('the set counts the sheets, not the sheet', () {
    // `1 of 1` on the first page of a four-page set reads as a complete set.
    // The count is the set's, so a sheet cannot print a total of its own.
    const SheetTitle second = SheetTitle(
      project: 'ASTRUCT - sample',
      sheetNumber: 2,
      sheetCount: 3,
      date: '2026-12-27',
      scales: '1:30 / 1:10 / 1:5',
    );
    expect(second.of, '2 of 3');
    expect(second.fields['OF'], '2 of 3');
    expect(second.setIsConsistent, isTrue);

    // A sheet numbered above its set's count is a sheet from another set.
    const SheetTitle beyond = SheetTitle(
      project: 'ASTRUCT - sample',
      sheetNumber: 4,
      sheetCount: 3,
      date: '2026-12-27',
      scales: '1:30 / 1:10 / 1:5',
    );
    expect(beyond.setIsConsistent, isFalse);
    // And a set of one still says one, rather than leaving the field blank.
    const SheetTitle alone = SheetTitle(
      project: 'ASTRUCT - sample',
      sheetNumber: 1,
      sheetCount: 1,
      date: '2026-12-27',
      scales: '1:30 / 1:10 / 1:5',
    );
    expect(alone.of, '1 of 1');
  });
  test('the gap between views has a floor under it', () {
    // The gap came down from six to five when the row grew by the cell's
    // padding - the same kind of move as lowering a drawing floor to fit a
    // sheet. Five is the floor, and a sheet packed tighter refuses.
    expect(kCellGapMinMm, 5);
    final StairSheetPainter tight = StairSheetPainter(
      sheets: _sheets(),
      t: AppTokens.dark,
      gapMm: kCellGapMinMm - 1,
      title: const SheetTitle(
        project: 'ASTRUCT - sample',
        sheetNumber: 1,
        sheetCount: 1,
        date: '2026-12-27',
        scales: '1:30 / 1:10 / 1:5',
      ),
    );
    expect(() => tight.layout(DrawingScale.a3WidthMm), throwsStateError);
  });
  test('a sheet that lost numbers says so on the paper', () {
    // Five of the sample stair's dimensions measure nothing the views draw -
    // the run and the rise of the side view, the storey of the elevation, and
    // the section's t and cover - so they are dropped rather than moved. A
    // sheet short of five numbers must read as short: the count is printed
    // above the title block, in the words of the numbers themselves.
    final StairSheetPainter painter = StairSheetPainter(
      sheets: _sheets(),
      t: AppTokens.dark,
      title: const SheetTitle(
        project: 'ASTRUCT - sample',
        sheetNumber: 1,
        sheetCount: 1,
        date: '2026-12-27',
        scales: '1:30 / 1:10 / 1:5',
      ),
      labelStyle: const TextStyle(fontFamily: 'Roboto'),
    );
    painter.paint(
      Canvas(ui.PictureRecorder()),
      Size(
        DrawingScale.pxForMm(DrawingScale.a3WidthMm),
        DrawingScale.pxForMm(DrawingScale.a3HeightMm),
      ),
    );
    expect(painter.lostDims, contains('RUN 5.04 m'));
    expect(painter.lostDims, contains('RISE 2.83 m'));
    expect(painter.lostDims, contains('STOREY 3.00 m'));
    expect(painter.lostDims, contains('t 150'));
    expect(painter.lostDims, contains('c 20'));
    expect(painter.omittedLine, startsWith('OMITTED'));
    // And the sheet is not for issue: a caller that exports a PDF asks this
    // first, and the sheet carries the stamp across its middle while it is
    // true - a line above the title block is a line a reader skips.
    expect(painter.isIssuable, isFalse);
    expect(painter.issueStamp, startsWith('NOT FOR ISSUE'));
    expect(painter.issueStamp, contains('${painter.lostDims.length}'));
    for (final String dim in painter.lostDims) {
      expect(painter.omittedLine, contains(dim));
    }
  });
}

/// True when [p] lies on one of the lines, to a thousandth of a pixel.
bool _onAnyLine(Offset p, List<List<Offset>> lines) =>
    lines.any((List<Offset> l) => _distanceToSegment(p, l[0], l[1]) < 1e-6);

/// The distance from a point to a segment, in pixels.
double _distanceToSegment(Offset p, Offset a, Offset b) {
  final Offset ab = b - a;
  final double len2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (len2 < 1e-9) return (p - a).distance;
  final double t =
      (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}
